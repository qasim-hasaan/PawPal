// App state: loading, saving, undo, multi-tab sync, photos and every action that changes data.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'browser/browser.dart';
import 'logic/backup.dart';
import 'logic/care.dart';
import 'logic/format.dart';
import 'logic/insights.dart';
import 'logic/local.dart';
import 'logic/storage.dart';

const version = '2.0.0';

final _random = Random.secure();
String newId() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Drops null and empty-string values, as JSON.stringify drops undefined in the web app.
Json compact(Json value) => value..removeWhere((_, v) => v == null);

class Toast {
  Toast(this.message, this.snapshot);
  final String message;
  final Json? snapshot;
}

class AppState extends ChangeNotifier {
  AppState(this.browser, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    mode = _readMode();
    today = dateKey(now);
    calendarDay = today;
    expenseMonth = today;
    load();
    browser.onStorage(_onStorage);
    browser.onMediaChange(_changed);
    browser.onVisible(tick);
    browser.onConnection(_changed);
    _alertedUntil = now;
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) => tick());
  }

  final Browser browser;
  final DateTime Function() _clock;
  DateTime get now => _clock();
  KeyValueStore get store => browser.store;
  Timer? _ticker, _toastTimer;

  String mode = 'real';
  Json? data;
  String loadError = '';
  late String today;
  String? storageError;
  Toast? toast;

  /// The occurrence key the person just completed, so its row can celebrate.
  String? justDone;

  // Screen state that is not saved, as in the web app.
  String calendarView = 'week', calendarPet = 'active', calendarCategory = 'all';
  late String calendarDay;
  String wellnessRange = 'recent', wellnessKind = 'all', wellnessQuery = '';
  late String expenseMonth;
  int onboardingStep = 0;
  Json onboardingDraft = {};
  bool onboardingReady = false;
  StorageInfo storage = const StorageInfo(null, null, false);

  @override
  void dispose() {
    _ticker?.cancel();
    _toastTimer?.cancel();
    super.dispose();
  }

  void _changed() => notifyListeners();

  /// Rebuilds after a change to screen state (filters, views) that is not saved.
  void refresh() => notifyListeners();

  String _readMode() {
    try {
      return store.getItem(Keys.mode) == 'demo' ? 'demo' : 'real';
    } catch (_) {
      return 'real';
    }
  }

  String get storeKey => mode == 'demo' ? Keys.demo : Keys.real;
  Json get settings => (data?['settings'] as Map?)?.cast<String, dynamic>() ?? defaultSettings();
  List<Json> get pets => data == null ? const [] : listOf(data!, 'pets');
  List<Json> get visiblePets => pets.where((pet) => pet['archived'] != true).toList();
  Json? petById(String? id) => pets.where((pet) => pet['id'] == id).firstOrNull;
  Json? get activePet =>
      pets.where((pet) => pet['id'] == data?['activePetId'] && pet['archived'] != true).firstOrNull ?? visiblePets.firstOrNull;
  bool get needsOnboarding => data != null && mode == 'real' && settings['onboarded'] != true;

  bool get dark => settings['theme'] == 'dark' || (settings['theme'] == 'system' && browser.prefersDark);
  bool get reducedMotion => settings['motion'] == 'reduced' || (settings['motion'] == 'system' && browser.prefersReducedMotion);

  void load() {
    loadError = '';
    try {
      final result = loadCare(store, storeKey);
      if (result.data != null) {
        data = result.data;
        if (result.migrated) {
          try {
            saveCare(data!, store, storeKey);
          } catch (_) {/* keep working in memory; the old copy is untouched */}
        }
      } else if (mode == 'demo') {
        data = demoData(today);
        saveCare(data!, store, storeKey);
      } else {
        data = emptyData();
      }
    } catch (error) {
      data = null;
      loadError = error is FormatException ? error.message : 'Unknown problem';
    }
    if (data != null) setPrefs(settings);
  }

  // ---------- saving ----------

  /// Applies a change to a copy, validates and saves it, and only then makes it the current data.
  bool commit(void Function(Json draft) change, {String? message, bool undo = false, String? done}) {
    final before = data!;
    final draft = clone(before);
    change(draft);
    final problem = validateData(draft); // never write data that the next load would refuse
    if (problem != null) {
      storageError = 'PawPal did not save this change: $problem';
      notifyListeners();
      return false;
    }
    try {
      saveCare(draft, store, storeKey);
    } catch (error) {
      storageError = '$error'.contains('Quota')
          ? 'PawPal could not save: this browser’s storage is full. Export a backup, then delete old photos or records.'
          : 'PawPal could not save this change. Check that this browser allows site storage.';
      notifyListeners();
      return false;
    }
    data = draft;
    setPrefs(settings);
    storageError = null;
    justDone = done;
    if (message != null) notify(message, undo ? before : null);
    notifyListeners();
    return true;
  }

  void undo() {
    final snapshot = toast?.snapshot;
    toast = null;
    if (snapshot == null) return notifyListeners();
    try {
      saveCare(snapshot, store, storeKey);
    } catch (_) {
      storageError = 'PawPal could not undo because saving failed.';
      return notifyListeners();
    }
    data = snapshot;
    setPrefs(settings);
    justDone = null;
    notify('Undone');
    notifyListeners();
  }

  void notify(String message, [Json? snapshot]) {
    _toastTimer?.cancel();
    toast = Toast(message, snapshot);
    _toastTimer = Timer(Duration(milliseconds: snapshot != null ? 6000 : 3500), dismissToast);
    notifyListeners();
  }

  void dismissToast() {
    _toastTimer?.cancel();
    toast = null;
    notifyListeners();
  }

  // Another tab saved: reload so this tab's next save does not overwrite that change.
  void _onStorage(String? key) {
    if (key == Keys.mode) {
      mode = _readMode();
    } else if (key != storeKey && key != null) {
      return;
    }
    load();
    notifyListeners();
  }

  /// Midnight rollover, and overdue labels that change as time passes.
  void tick() {
    _sendAlerts();
    final current = dateKey(now);
    if (current != today) {
      if (calendarDay == today) calendarDay = current;
      today = current;
    }
    notifyListeners();
  }

  // ---------- photos ----------

  final _photos = <String, Future<Photo?>>{};
  Future<Photo?> photo(String id) => _photos[id] ??= browser.getPhoto(id).catchError((Object _) => null);

  Future<String> storePhoto(Photo photo) async {
    final id = newId();
    await browser.putPhoto(id, photo);
    _photos[id] = Future.value(photo);
    return id;
  }

  Future<void> deletePhoto(String? id) async {
    if (id == null) return;
    _photos.remove(id);
    try {
      await browser.deletePhoto(id);
    } catch (_) {/* already gone or storage blocked */}
  }

  // ---------- tasks ----------

  Json? reminder(String id) => listOf(data!, 'reminders').where((item) => item['id'] == id).firstOrNull;
  Map? outcome(String id, String day) => ((data!['outcomes'] as Map)[id] as Map?)?[day] as Map?;

  bool toggleTask(String id, String day) {
    final item = reminder(id);
    if (item == null) return false;
    final done = outcome(id, day)?['done'] != true;
    return commit((draft) => setOutcome(draft, id, day, {'done': done, 'skipped': null}),
        message: done ? '${item['title']} done' : '${item['title']} marked not done', undo: true, done: done ? '$id|$day' : null);
  }

  bool snooze(String id, String day, int minutes) {
    final item = reminder(id);
    if (item == null || minutes <= 0) return false;
    final until = snoozeUntil(outcome(id, day), day, item['time'] as String, minutes, now);
    final label = minutes >= 60 && minutes % 60 == 0 ? '${minutes ~/ 60} hour${minutes == 60 ? '' : 's'}' : '$minutes minutes';
    final otherDay = dateKey(until) != today ? ' ${formatDate(dateKey(until), 'short')}' : '';
    return commit(
        (draft) => setOutcome(draft, id, day, {'snoozedUntil': until.toUtc().toIso8601String(), 'moved': null, 'done': null}),
        message: '${item['title']} snoozed $label, to ${formatTime(clockTime(until))}$otherDay',
        undo: true);
  }

  bool moveTask(String id, String day, DateTime when) {
    final item = reminder(id);
    if (item == null) return false;
    return commit(
        (draft) => setOutcome(draft, id, day, {'snoozedUntil': when.toUtc().toIso8601String(), 'moved': true, 'done': null, 'skipped': null}),
        message: '${item['title']} moved to ${formatDate(dateKey(when), 'short')} at ${formatTime(clockTime(when))}',
        undo: true);
  }

  bool skipTask(String id, String day) {
    final skipped = outcome(id, day)?['skipped'] != true;
    return commit((draft) => setOutcome(draft, id, day, {'skipped': skipped, 'done': null}),
        message: skipped ? 'Skipped this time' : 'No longer skipped', undo: true);
  }

  /// "Record feeding" and "Record walk": a journal entry, and the next matching task marked done.
  bool quickRecord(String kind) {
    final pet = activePet!;
    final category = kind == 'meal' ? 'meal' : 'walk';
    final label = kind == 'meal' ? 'Feeding' : 'Walk';
    final pending = careForDay(data!, pet['id'] as String, today)
        .where((row) => row.reminder['category'] == category && !row.done && !row.skipped)
        .firstOrNull;
    return commit((draft) {
      (draft['entries'] as List).add({
        'id': newId(), 'petId': pet['id'], 'kind': kind == 'meal' ? 'meal' : 'exercise', 'date': today,
        'time': clockTime(now), 'notes': kind == 'meal' ? '' : 'Walk', if (pending != null) 'taskKey': pending.key,
      });
      if (pending != null) setOutcome(draft, pending.id, pending.originalDay, {'done': true});
    },
        message: pending != null ? '$label recorded and “${pending.reminder['title']}” marked done' : '$label recorded in the journal',
        undo: true,
        done: pending?.key);
  }

  bool toggleCollapseDone() => commit((draft) => draft['settings']['collapseDone'] = draft['settings']['collapseDone'] != true);

  // ---------- pets ----------

  bool activatePet(String id) =>
      commit((draft) => draft['activePetId'] = id, message: 'Showing ${petById(id)?['name']}');

  bool archivePet(String id) {
    final name = petById(id)?['name'];
    return commit((draft) {
      for (final pet in listOf(draft, 'pets')) {
        if (pet['id'] == id) pet['archived'] = true;
      }
      if (draft['activePetId'] == id) {
        draft['activePetId'] = listOf(draft, 'pets').where((pet) => pet['archived'] != true).firstOrNull?['id'];
      }
    }, message: '$name archived');
  }

  bool restorePet(String id) => commit((draft) {
        for (final pet in listOf(draft, 'pets')) {
          if (pet['id'] == id) pet['archived'] = false;
        }
        final active = listOf(draft, 'pets').any((pet) => pet['id'] == draft['activePetId'] && pet['archived'] != true);
        if (!active) draft['activePetId'] = id;
      }, message: 'Pet restored');

  bool deletePet(String id) {
    final pet = petById(id);
    if (pet == null) return false;
    final photos = [
      pet['photoId'],
      ...listOf(data!, 'memories').where((memory) => memory['petId'] == id).map((memory) => memory['photoId']),
      for (final entry in listOf(data!, 'entries').where((entry) => entry['petId'] == id)) ...[entry['photoId'], for (final file in (entry['attachments'] as List?) ?? const []) (file as Map)['id']],
    ].whereType<String>();
    if (!commit((draft) => removePet(draft, id), message: '${pet['name']} deleted')) return false;
    for (final photo in photos) {
      deletePhoto(photo);
    }
    return true;
  }

  // ---------- records ----------

  bool deleteEntry(String id) {
    final entry = listOf(data!, 'entries').where((item) => item['id'] == id).firstOrNull;
    final saved = commit((draft) => removeEntry(draft, id), message: 'Entry deleted', undo: true);
    if (saved) deleteFilesLater([entry?['photoId'] as String?, for (final file in (entry?['attachments'] as List?) ?? const []) (file as Map)['id'] as String?]);
    return saved;
  }

  bool deleteReminder(String id) => commit((draft) => removeReminder(draft, id), message: 'Reminder deleted', undo: true);

  bool deleteExpense(String id) => commit((draft) {
        final expense = listOf(draft, 'expenses').where((item) => item['id'] == id).firstOrNull;
        (draft['expenses'] as List).removeWhere((item) => (item as Map)['id'] == id);
        if (expense?['entryId'] != null) {
          for (final entry in listOf(draft, 'entries')) {
            if (entry['id'] == expense!['entryId']) entry.remove('cost');
          }
        }
      }, message: 'Expense deleted', undo: true);

  bool deleteMemory(String id) {
    final memory = listOf(data!, 'memories').where((item) => item['id'] == id).firstOrNull;
    if (!commit((draft) => (draft['memories'] as List).removeWhere((item) => (item as Map)['id'] == id), message: 'Memory deleted')) {
      return false;
    }
    deletePhoto(memory?['photoId'] as String?);
    return true;
  }

  /// Duplicates a reminder and returns the copy's id.
  String? duplicateReminder(String id) {
    final item = reminder(id);
    if (item == null) return null;
    final copy = clone(item)
      ..['id'] = newId()
      ..['title'] = '${item['title']} (copy)'
      ..['date'] = before(item['date'] as String, today) ? today : item['date']
      ..remove('linkedEntryId');
    return commit((draft) => (draft['reminders'] as List).add(copy), message: 'Reminder duplicated') ? copy['id'] as String : null;
  }

  // ---------- settings and inbox ----------

  bool setSetting(String key, Object value) => commit((draft) => draft['settings'][key] = value, message: 'Saved');
  bool setNotify(String key, bool value) => commit((draft) => draft['settings']['notify'][key] = value, message: 'Saved');
  bool setUnit(String unit) => commit((draft) => draft['settings']['unit'] = unit);

  List<InboxItem> get inbox => data == null ? const [] : notifications(data!, today, now);
  int get unread => inbox.where((item) => !item.read).length;
  bool markRead(String id) => commit((draft) => draft['inbox']['read'][id] = true);
  bool markAllRead() => commit((draft) {
        for (final item in notifications(draft, today, now)) {
          draft['inbox']['read'][item.id] = true;
        }
      }, message: 'All marked as read');

  Future<void> refreshStorage() async {
    final info = await browser.storageInfo();
    if (info.usage != storage.usage || info.quota != storage.quota || info.persisted != storage.persisted) {
      storage = info;
      notifyListeners();
    }
  }

  Future<void> askPersist() async {
    final granted = await browser.persist();
    notify(granted ? 'The browser will keep PawPal’s data' : 'The browser did not allow this. Keep regular backups.');
    await refreshStorage();
  }

  // ---------- sample data, reset and recovery ----------

  void enterDemo() {
    mode = 'demo';
    store.setItem(Keys.mode, 'demo');
    load();
    notifyListeners();
  }

  void exitDemo() {
    mode = 'real';
    store.removeItem(Keys.mode);
    load();
    resetOnboarding();
    notifyListeners();
  }

  void resetOnboarding() {
    onboardingStep = 0;
    onboardingDraft = {};
    onboardingReady = false;
  }

  Future<void> deleteAll() async {
    final ids = [...photoIds(data!), ...fileIds(data!)];
    store.removeItem(storeKey);
    if (mode == 'real') store.removeItem(Keys.legacy);
    for (final id in ids) {
      await deletePhoto(id);
    }
    load();
    resetOnboarding();
    notify('All data deleted');
  }

  void recoveryExport() =>
      browser.download('pawpal-unreadable-$today.json', store.getItem(storeKey) ?? store.getItem(Keys.legacy) ?? '');

  void recoveryReset() {
    final copy = setAsideUnreadable(store, storeKey, now);
    if (copy == null && mode == 'real') setAsideUnreadable(store, Keys.legacy, now);
    load();
    notify('Started fresh. The unreadable data was kept under a separate key.');
  }

  // ---------- backup ----------

  Future<void> exportBackup() async {
    final photos = <String, String>{}, files = <String, String>{};
    var missing = 0;
    for (final (ids, target) in [(photoIds(data!), photos), (fileIds(data!), files)]) {
      for (final id in ids) {
        try {
          final found = await browser.getPhoto(id);
          if (found != null) {
            target[id] = found.toDataUrl();
          } else {
            missing++;
          }
        } catch (_) {
          missing++;
        }
      }
    }
    browser.download('pawpal-backup-$today.json', jsonEncode(buildBackup(data!, photos, now, files)));
    notify('Backup downloaded${missing > 0 ? '. $missing photo${missing == 1 ? '' : 's'} or document${missing == 1 ? '' : 's'} could not be read' : ''}');
  }

  /// Replaces all data with a checked backup. Returns a problem, or null when restored.
  Future<String?> restoreBackup(Backup backup) async {
    try {
      for (final entry in [...backup.photos.entries, ...backup.files.entries]) {
        await browser.putPhoto(entry.key, Photo.fromDataUrl(entry.value));
        _photos.remove(entry.key);
      }
    } catch (_) {
      return 'The photos could not be stored. Nothing was replaced.';
    }
    final next = backup.data;
    next['settings']['onboarded'] = true;
    try {
      saveCare(next, store, Keys.real);
    } catch (_) {
      return 'There is not enough storage to restore this backup. Nothing was replaced.';
    }
    if (mode == 'demo') {
      mode = 'real';
      store.removeItem(Keys.mode);
    }
    data = next;
    loadError = '';
    setPrefs(settings);
    notify('Backup restored');
    return null;
  }

  // ---------- connection, text size and alerts ----------

  bool get online => browser.online;
  double get textScale => (settings['textScale'] as num?)?.toDouble().clamp(1.0, 1.4) ?? 1.0;

  late DateTime _alertedUntil;

  /// Shows a system notification for each reminder whose alert time passed since the last check, while the app is open.
  void _sendAlerts() {
    final from = _alertedUntil, to = now;
    _alertedUntil = to;
    if (data == null || settings['alerts'] != true || browser.notificationPermission != 'granted' || inQuietHours(settings, to)) return;
    // After a long sleep, only alert for the last ten minutes instead of a burst of old ones.
    final start = to.difference(from) > const Duration(minutes: 10) ? to.subtract(const Duration(minutes: 10)) : from;
    for (final alert in dueAlerts(data!, start, to)) {
      browser.showNotification(alert.title, alert.body, alert.key);
    }
  }

  /// Asks the browser for permission, then turns alerts on. Returns the browser's answer.
  Future<String> enableAlerts() async {
    final permission = browser.notificationPermission == 'granted' ? 'granted' : await browser.requestNotifications();
    if (permission == 'granted') {
      commit((draft) => draft['settings']['alerts'] = true, message: 'Alerts on while PawPal is open');
    } else {
      notifyListeners();
    }
    return permission;
  }

  bool disableAlerts() => commit((draft) => draft['settings']['alerts'] = false, message: 'Alerts off');

  bool setQuietHours(Map<String, Object> value) =>
      commit((draft) => draft['settings']['quietHours'] = {...?(draft['settings']['quietHours'] as Map?), ...value}, message: 'Saved');

  // ---------- weekly summary ----------

  bool summaryHidden(String petId, String week) => ((settings['summaryHidden'] as Map?) ?? const {})['$petId|$week'] == true;

  bool hideSummary(String petId, String week) => commit((draft) {
        final hidden = (draft['settings']['summaryHidden'] as Map?) ?? {};
        hidden['$petId|$week'] = true;
        draft['settings']['summaryHidden'] = hidden;
      }, message: 'Weekly summary dismissed', undo: true);

  // ---------- moments ----------

  bool toggleSavedMoment(String id) {
    final moment = listOf(data!, 'memories').where((item) => item['id'] == id).firstOrNull;
    if (moment == null) return false;
    final saved = moment['saved'] != true;
    return commit((draft) {
      for (final item in listOf(draft, 'memories')) {
        if (item['id'] == id) saved ? item['saved'] = true : item.remove('saved');
      }
    }, message: saved ? 'Saved' : 'Removed from saved');
  }

  /// Deletes stored files once the undo window is over, if nothing refers to them any more.
  void deleteFilesLater(Iterable<String?> ids) {
    final list = ids.whereType<String>().toList();
    if (list.isEmpty) return;
    Timer(const Duration(seconds: 8), () {
      final current = data;
      if (current == null) return;
      final used = {...photoIds(current), ...fileIds(current)};
      for (final id in list) {
        if (!used.contains(id)) deletePhoto(id);
      }
    });
  }

  // ---------- providers and bookings ----------

  bool saveProvider(Json provider) {
    final exists = providerById(data!, provider['id'] as String?) != null;
    return commit((draft) {
      final list = draft['providers'] as List;
      if (exists) {
        list[list.indexWhere((item) => (item as Map)['id'] == provider['id'])] = provider;
      } else {
        list.add(provider);
      }
    }, message: exists ? 'Provider saved' : '${provider['name']} added');
  }

  bool toggleSavedProvider(String id) {
    final saved = providerById(data!, id)?['saved'] != true;
    return commit((draft) {
      for (final item in listOf(draft, 'providers')) {
        if (item['id'] == id) saved ? item['saved'] = true : item.remove('saved');
      }
    }, message: saved ? 'Saved' : 'Removed from saved');
  }

  /// Upcoming bookings are canceled with the provider; history keeps the provider's name.
  bool deleteProvider(String id) {
    final provider = providerById(data!, id);
    if (provider == null) return false;
    return commit((draft) {
      (draft['providers'] as List).removeWhere((item) => (item as Map)['id'] == id);
      for (final booking in listOf(draft, 'bookings').where((b) => b['providerId'] == id)) {
        booking['providerName'] = provider['name'];
        if (booking['status'] == 'booked') {
          booking['status'] = 'canceled';
          if (truthy(booking['reminderId'])) removeReminder(draft, booking['reminderId'] as String);
          booking.remove('reminderId');
        }
      }
    }, message: '${provider['name']} deleted', undo: true);
  }

  Json _bookingReminder(Json booking, Json? provider, int? alert, [String? id]) => compact({
        'id': id ?? newId(), 'petId': booking['petId'], 'date': booking['date'], 'time': booking['time'], 'repeat': 'once',
        'days': <int>[], 'every': 1, 'until': '', 'category': kindOf(provider).category,
        'title': '${booking['service']}${provider != null ? ' at ${provider['name']}' : ''}',
        'notes': str(booking['notes']), 'bookingId': booking['id'], 'alert': alert,
      });

  /// Saves a new booking and puts it on Today and the calendar. Returns the booking id, or null when saving failed.
  String? book(Json booking, {int? alert = 60}) {
    final provider = providerById(data!, booking['providerId'] as String?);
    final id = newId();
    final reminder = _bookingReminder({...booking, 'id': id}, provider, alert);
    final next = compact({...booking, 'id': id, 'status': 'booked', 'reminderId': reminder['id']});
    final saved = commit((draft) {
      (draft['bookings'] as List).add(next);
      (draft['reminders'] as List).add(reminder);
    }, message: 'Booking saved and added to Today');
    return saved ? id : null;
  }

  bool rescheduleBooking(String id, String date, String time) {
    final booking = bookingById(data!, id);
    if (booking == null) return false;
    final provider = providerById(data!, booking['providerId'] as String?);
    return commit((draft) {
      final item = listOf(draft, 'bookings').firstWhere((b) => b['id'] == id);
      item['date'] = date;
      item['time'] = time;
      final reminderId = item['reminderId'] as String?;
      final existing = reminderId == null ? null : listOf(draft, 'reminders').where((r) => r['id'] == reminderId).firstOrNull;
      if (existing != null) {
        existing['date'] = date;
        existing['time'] = time;
        (draft['outcomes'] as Map).remove(reminderId);
      } else {
        final reminder = _bookingReminder(item, provider, 60);
        (draft['reminders'] as List).add(reminder);
        item['reminderId'] = reminder['id'];
      }
    }, message: 'Moved to ${formatDate(date, 'short')} at ${formatTime(time)}. Today is updated', undo: true);
  }

  bool cancelBooking(String id) => commit((draft) {
        final item = listOf(draft, 'bookings').firstWhere((b) => b['id'] == id);
        item['status'] = 'canceled';
        if (truthy(item['reminderId'])) removeReminder(draft, item['reminderId'] as String);
        item.remove('reminderId');
      }, message: 'Booking canceled and removed from Today', undo: true);

  /// Marks a booking as done, ticks its task, and can record what it cost.
  bool completeBooking(String id, {bool addExpense = false}) {
    final booking = bookingById(data!, id);
    if (booking == null) return false;
    final provider = providerById(data!, booking['providerId'] as String?);
    final price = booking['price'] as num?;
    return commit((draft) {
      final item = listOf(draft, 'bookings').firstWhere((b) => b['id'] == id);
      item['status'] = 'completed';
      if (truthy(item['reminderId']) && listOf(draft, 'reminders').any((r) => r['id'] == item['reminderId'])) {
        setOutcome(draft, item['reminderId'] as String, item['date'] as String, {'done': true});
      }
      if (addExpense && price != null && price > 0 && item['expenseId'] == null) {
        final expenseId = newId();
        final category = switch (provider?['kind']) { 'vet' => 'vet', 'grooming' => 'grooming', _ => 'other' };
        (draft['expenses'] as List).add({
          'id': expenseId, 'petId': item['petId'], 'date': item['date'], 'category': category, 'amount': price,
          'notes': '${item['service']}${provider != null ? ', ${provider['name']}' : ''}',
        });
        item['expenseId'] = expenseId;
      }
    }, message: addExpense && price != null && price > 0 ? 'Marked done and added to expenses' : 'Marked done', undo: true);
  }

  bool deleteBooking(String id) => commit((draft) {
        final item = listOf(draft, 'bookings').where((b) => b['id'] == id).firstOrNull;
        if (item != null && truthy(item['reminderId'])) removeReminder(draft, item['reminderId'] as String);
        (draft['bookings'] as List).removeWhere((b) => (b as Map)['id'] == id);
      }, message: 'Booking removed from history', undo: true);

  // ---------- onboarding ----------

  /// Saves the pet and routine from onboarding. Returns false when saving failed.
  Future<bool> finishOnboarding(List<Json> reminders) async {
    final draft = onboardingDraft;
    String? photoId;
    if (draft['photo'] is Photo) {
      try {
        photoId = await storePhoto(draft['photo'] as Photo);
      } catch (_) {
        photoId = null;
      }
    }
    final petId = newId();
    draft['count'] = reminders.length;
    onboardingReady = true; // set before commit: the router leaves /welcome once onboarded
    final saved = commit((next) {
      next['settings']['name'] = draft['name'] ?? '';
      next['settings']['onboarded'] = true;
      (next['pets'] as List).add(compact({
        'id': petId, 'name': draft['petName'], 'species': draft['species'],
        'breed': str(draft['breed']).isEmpty ? null : draft['breed'],
        'birthday': str(draft['birthday']).isEmpty ? null : draft['birthday'],
        'traits': str(draft['notes']).isEmpty ? null : draft['notes'],
        'photoId': photoId,
      }));
      next['activePetId'] = petId;
      (next['reminders'] as List).addAll(reminders.map((item) => {...item, 'petId': petId}));
      final kg = draft['weight'];
      if (kg is num) (next['entries'] as List).add({'id': newId(), 'petId': petId, 'kind': 'weight', 'date': today, 'time': clockTime(now), 'weight': kg, 'notes': 'First weight, from setup'});
    });
    if (!saved) onboardingReady = false;
    return saved;
  }

  void skipOnboarding(String name) {
    commit((draft) {
      draft['settings']['onboarded'] = true;
      draft['settings']['name'] = name;
    });
  }
}

/// Lets any widget below read the state and rebuild when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Whether animations should stay still. True outside the app, for example in isolated widget tests.
  static bool maybeReduced(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier?.reducedMotion ?? true;
}
