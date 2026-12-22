// Persistence: one JSON value per mode in a key-value store, plus migration and validation.
// On the web the store is the browser's localStorage, under the same keys the JavaScript app uses.
import 'dart:convert';

import 'care.dart';

class Keys {
  static const real = 'pawpal:care:v2';
  static const legacy = 'pawpal:care:v1';
  static const demo = 'pawpal:demo:v2';
  static const mode = 'pawpal:mode';
}

/// The few calls PawPal needs from localStorage. Tests use [MemoryStore].
abstract class KeyValueStore {
  String? getItem(String key);
  void setItem(String key, String value);
  void removeItem(String key);
  Iterable<String> get keys;
}

class MemoryStore implements KeyValueStore {
  final Map<String, String> values = {};
  @override
  String? getItem(String key) => values[key];
  @override
  void setItem(String key, String value) => values[key] = value;
  @override
  void removeItem(String key) => values.remove(key);
  @override
  Iterable<String> get keys => values.keys;
}

const _repeatsAllowed = {'once', 'daily', 'weekly', 'interval', 'monthly'};
const entryKinds = {'weight', 'meal', 'water', 'exercise', 'mood', 'appetite', 'grooming', 'note', 'vet', 'vaccine', 'medication'};
const expenseCategories = {
  'food': 'Food',
  'vet': 'Vet visits',
  'grooming': 'Grooming',
  'medication': 'Medication',
  'accessories': 'Accessories',
  'other': 'Other',
};

/// Returns the first problem found, or null when the data is usable.
String? validateData(Object? value) {
  if (value is! Map) return 'The file does not contain PawPal data.';
  final data = value;
  if (data['version'] != 2) return 'Unsupported data version: ${data['version'] ?? 'none'}.';
  for (final list in ['pets', 'reminders', 'entries', 'expenses', 'memories']) {
    final items = data[list];
    if (items is! List) return 'The $list list is missing.';
    if (items.any((item) => item is! Map || item['id'] is! String || (item['id'] as String).isEmpty)) {
      return 'An item in $list has no id.';
    }
    if (items.map((item) => (item as Map)['id']).toSet().length != items.length) return 'Two items in $list share an id.';
  }
  if (data['outcomes'] is! Map) return 'Task history is missing.';
  if (data['settings'] is! Map) return 'Settings are missing.';
  final pets = (data['pets'] as List).cast<Map>();
  final petIds = pets.map((pet) => pet['id']).toSet();
  for (final pet in pets) {
    if (pet['name'] is! String || (pet['name'] as String).trim().isEmpty) return 'A pet has no name.';
  }
  for (final item in (data['reminders'] as List).cast<Map>()) {
    final title = item['title'];
    if (!petIds.contains(item['petId'])) return 'Reminder "$title" belongs to a pet that does not exist.';
    if (title is! String || !isDateKey(item['date']) || !isTime(item['time'])) return 'Reminder "$title" has an invalid date or time.';
    if (!_repeatsAllowed.contains(item['repeat']) || !categories.containsKey(item['category'])) {
      return 'Reminder "$title" has an unknown repeat or category.';
    }
    if (truthy(item['until']) && !isDateKey(item['until'])) return 'Reminder "$title" has an invalid end date.';
  }
  for (final item in [...data['entries'] as List, ...data['expenses'] as List, ...data['memories'] as List].cast<Map>()) {
    if (!petIds.contains(item['petId'])) return 'A record belongs to a pet that does not exist.';
    if (!isDateKey(item['date'])) return 'A record has an invalid date.';
  }
  for (final entry in (data['entries'] as List).cast<Map>()) {
    if (!entryKinds.contains(entry['kind'])) return 'Unknown journal entry type: ${entry['kind']}.';
    final weight = entry['weight'];
    if (entry['kind'] == 'weight' && !(weight is num && weight.isFinite && weight > 0)) return 'A weight entry has no valid weight.';
  }
  for (final expense in (data['expenses'] as List).cast<Map>()) {
    final amount = expense['amount'];
    if (amount is! num || !amount.isFinite || amount < 0 || !expenseCategories.containsKey(expense['category'])) {
      return 'An expense has an invalid amount or category.';
    }
  }
  // Providers and bookings are Flutter-only lists, so the web app may leave a booking whose pet it deleted. That is not damage.
  for (final list in ['providers', 'bookings']) {
    final items = data[list];
    if (items == null) continue;
    if (items is! List || items.any((item) => item is! Map || item['id'] is! String || (item['id'] as String).isEmpty)) return 'An item in $list has no id.';
    if (items.map((item) => (item as Map)['id']).toSet().length != items.length) return 'Two items in $list share an id.';
  }
  for (final booking in ((data['bookings'] as List?) ?? const []).cast<Map>()) {
    if (!isDateKey(booking['date']) || !isTime(booking['time'])) return 'A booking has an invalid date or time.';
  }
  for (final provider in ((data['providers'] as List?) ?? const []).cast<Map>()) {
    if (provider['name'] is! String || (provider['name'] as String).trim().isEmpty) return 'A provider has no name.';
  }
  final active = data['activePetId'];
  if (active != null && !petIds.contains(active)) return 'The active pet does not exist.';
  return null;
}

/// Version 1 (the first release) to version 2. Keeps every id, date and record as it was.
Json migrateV1(Object? value) {
  if (value is! Map || value['version'] != 1 || value['pets'] is! List || value['reminders'] is! List ||
      value['entries'] is! List || value['outcomes'] is! Map) {
    throw const FormatException('Unsupported PawPal data');
  }
  final old = clone(value.cast<String, dynamic>());
  return {
    'version': 2,
    'settings': {...defaultSettings(), 'onboarded': true},
    'activePetId': old['activePetId'],
    'pets': old['pets'],
    'reminders': [
      for (final item in (old['reminders'] as List).cast<Json>())
        item['repeat'] == 'weekly' ? {...item, 'days': [weekday(item['date'] as String)]} : item,
    ],
    'outcomes': old['outcomes'],
    'entries': old['entries'],
    'expenses': <Json>[],
    'memories': <Json>[],
    'inbox': {'read': <String, dynamic>{}},
  };
}

/// Fill settings and inbox that older saves may lack, then validate.
Json normalize(Object? value) {
  if (value is! Map) throw const FormatException('The file does not contain PawPal data.');
  final data = value.cast<String, dynamic>();
  final settings = (data['settings'] as Map?)?.cast<String, dynamic>() ?? {};
  data['settings'] = {
    ...defaultSettings(),
    ...settings,
    'notify': {...defaultSettings()['notify'] as Map, ...?(settings['notify'] as Map?)},
  };
  data['inbox'] ??= {'read': <String, dynamic>{}};
  data['providers'] ??= <Json>[];
  data['bookings'] ??= <Json>[];
  final problem = validateData(data);
  if (problem != null) throw FormatException(problem);
  return data;
}

class LoadResult {
  const LoadResult(this.data, {this.migrated = false});
  final Json? data;
  final bool migrated;
}

/// Returns the saved data, migrated v1 data, or null data when nothing is saved.
/// Throws a [FormatException] on unreadable data; the caller must not overwrite it.
LoadResult loadCare(KeyValueStore store, [String key = Keys.real]) {
  final saved = store.getItem(key);
  if (saved != null) return LoadResult(normalize(jsonDecode(saved)));
  if (key == Keys.real) {
    final legacy = store.getItem(Keys.legacy);
    if (legacy != null) {
      final data = migrateV1(jsonDecode(legacy));
      final problem = validateData(data);
      if (problem != null) throw FormatException(problem);
      return LoadResult(data, migrated: true);
    }
  }
  return const LoadResult(null);
}

void saveCare(Json data, KeyValueStore store, [String key = Keys.real]) => store.setItem(key, jsonEncode(data));

/// Keeps unreadable data under a new key before starting fresh, so nothing is lost.
String? setAsideUnreadable(KeyValueStore store, [String key = Keys.real, DateTime? now]) {
  final raw = store.getItem(key);
  if (raw == null) return null;
  final copy = '$key:unreadable:${(now ?? DateTime.now()).millisecondsSinceEpoch}';
  store.setItem(copy, raw);
  store.removeItem(key);
  return copy;
}
