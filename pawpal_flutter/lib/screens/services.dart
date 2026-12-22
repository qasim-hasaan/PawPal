// Services: your own vets, groomers, walkers and sitters, and the bookings you make with them.
// Nothing here is fetched from the internet. Bookings are your record of what you arranged, and they land on Today.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../kit.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/local.dart';
import '../motion.dart';
import '../pawpal_design.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

String _price(num? price) => price == null ? '' : formatMoney(price);
String _service(Json booking) => [
      booking['service'],
      if (booking['minutes'] != null) '${booking['minutes']} min',
    ].join(', ');
String _providerName(Json data, Json booking) =>
    providerById(data, booking['providerId'] as String?)?['name'] as String? ?? str(booking['providerName']).ifEmpty('Provider removed');

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

// ---------- Services (list of your providers) ----------

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});
  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final _query = TextEditingController();
  String _kind = 'all', _sort = 'name';
  bool _saved = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
        _query.clear();
        _kind = 'all';
        _saved = false;
      });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final data = state.data!;
    final all = listOf(data, 'providers');
    final q = _query.text.trim().toLowerCase();
    final lastBooked = <String, String>{};
    for (final booking in listOf(data, 'bookings')) {
      final id = booking['providerId'] as String?;
      if (id != null && (lastBooked[id] ?? '').compareTo(booking['date'] as String) < 0) lastBooked[id] = booking['date'] as String;
    }
    final list = all.where((provider) {
      if (_kind != 'all' && provider['kind'] != _kind) return false;
      if (_saved && provider['saved'] != true) return false;
      if (q.isEmpty) return true;
      return [provider['name'], provider['address'], provider['notes'], ...servicesOf(provider).map((s) => s['name'])]
          .any((v) => v is String && v.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) => switch (_sort) {
            'recent' => (lastBooked[b['id']] ?? '').compareTo(lastBooked[a['id']] ?? ''),
            'price' => (lowestPrice(a) ?? double.infinity).compareTo(lowestPrice(b) ?? double.infinity),
            _ => (a['name'] as String).toLowerCase().compareTo((b['name'] as String).toLowerCase()),
          });
    final upcoming = listOf(data, 'bookings').where((b) => b['status'] == 'booked' && !before(b['date'] as String, state.today)).toList()
      ..sort((a, b) => '${a['date']}${a['time']}'.compareTo('${b['date']}${b['time']}'));
    final kinds = {for (final provider in all) provider['kind'] as String? ?? 'other'};
    final width = screenWidth(context);
    final columns = width > 1180 ? 3 : width > 640 ? 2 : 1;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DesignHeader('Services', contextLabel: str(state.activePet?['name']),
        action: IconBtn('calendar', label: 'My bookings', glyph: const DesignGlyph('calendar'), onPressed: () => context.go('/bookings'))),
      if (upcoming.isNotEmpty) ...[_NextBooking(booking: upcoming.first, more: upcoming.length - 1), const Gap(24)],
      if (all.isEmpty)
        EmptyState(
          title: 'Add the places you trust',
          body: 'Save your vet, groomer, walker or sitter with their services and prices. Then book a visit in a few taps and it appears on Today.',
          mood: 'happy',
          pet: state.activePet,
          actionLabel: 'Add a provider',
          onAction: () => editProvider(context),
        )
      else ...[
        const SectionHead('Find care'),
        SearchBox(controller: _query, label: 'Search providers and services', glyph: const Center(widthFactor: 1, child: DesignGlyph('pin')), onChanged: (_) => setState(() {})),
        const Gap(12),
        PillRow(label: 'Filter providers', children: [
          FilterPill('All', selected: _kind == 'all', onTap: () => setState(() => _kind = 'all')),
          for (final entry in providerKinds.entries)
            if (kinds.contains(entry.key))
              FilterPill(entry.value.label, icon: entry.value.icon, selected: _kind == entry.key, onTap: () => setState(() => _kind = _kind == entry.key ? 'all' : entry.key)),
          FilterPill('Saved', icon: 'bookmark', selected: _saved, onTap: () => setState(() => _saved = !_saved)),
        ]),
        const Gap(12),
        const Gap(14),
        if (list.isEmpty)
          EmptyState(
            title: 'No providers match',
            body: 'Nothing you saved matches these filters. Clear them to see all ${plural(all.length, 'provider')}.',
            showArt: false,
            actionLabel: 'Clear filters',
            icon: 'filter',
            onAction: _clear,
          )
        else
          Grid(columns: columns, gap: 8, children: [for (final provider in list)
            if (columns == 1) DesignRow(kindOf(provider).icon, str(provider['name']), tone: kindOf(provider).tone,
              detail: [kindOf(provider).label, str(provider['address'])].where((s) => s.isNotEmpty).join(' · '),
              onTap: () => context.push('/provider/${Uri.encodeComponent(provider['id'] as String)}'),
              trailing: lowestPrice(provider) == null ? null : Text('From ${_price(lowestPrice(provider))}', style: sansStyle(13, weight: FontWeight.w700)))
            else _ProviderCard(provider: provider, lastBooked: lastBooked[provider['id']]),
          ]),
        const Gap(14),
        Row(children: [
          Expanded(child: Semantics(liveRegion: true, child: Muted(plural(list.length, 'provider'), size: 14.4))),
          SizedBox(
            width: 200,
            child: Select(label: 'Sort', value: _sort, options: const {'name': 'Sort: Name', 'recent': 'Sort: Recently booked', 'price': 'Sort: Lowest price'}, onChanged: (v) => setState(() => _sort = v)),
          ),
        ]),

      ],
      const Gap(16),
      Align(alignment: Alignment.centerLeft, child: Btn('Add a provider', icon: 'plus', onPressed: () => editProvider(context))),
      const Gap(16),
      const Muted('PawPal does not search for businesses or take payments. Providers, prices and bookings are what you enter, and they stay on this device.', size: 13.8),
    ]);
  }
}

class _NextBooking extends StatefulWidget {
  const _NextBooking({required this.booking, required this.more});
  final Json booking;
  final int more;
  @override
  State<_NextBooking> createState() => _NextBookingState();
}

class _NextBookingState extends State<_NextBooking> {
  bool _pressed = false;
  void _press(bool down) {
    if (_pressed != down) setState(() => _pressed = down);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final reduced = AppScope.maybeReduced(context);
    final booking = widget.booking, more = widget.more;
    final date = booking['date'] as String;
    final day = localDate(date);
    final when = relativeDay(date, state.today);
    void open() => context.push('/booking/${Uri.encodeComponent(booking['id'] as String)}');
    final card = AnimatedContainer(
      duration: reduced ? Duration.zero : Motion.press,
      curve: Motion.easeOut,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _pressed ? Color.lerp(designForest, Colors.black, .22) : designForest, borderRadius: BorderRadius.circular(25)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: Text('UPCOMING BOOKING', style: sansStyle(11, weight: FontWeight.w700, color: designLime))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: designLime, borderRadius: BorderRadius.circular(99)),
            child: Text('${when[0].toUpperCase()}${when.substring(1)}', style: sansStyle(13, weight: FontWeight.w700, color: designForest)),
          ),
        ]),
        const Gap(12),
        Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: 64, minHeight: 68),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: designGold, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              Text(monthNames[day.month - 1].substring(0, 3).toUpperCase(),
                style: sansStyle(12, weight: FontWeight.w800, color: designForest)),
              Text('${day.day}', style: designTitleStyle(30, color: designForest)),
            ]),
          ),
          const Gap(16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(formatTime(booking['time'] as String), style: designTitleStyle(34, color: designLime)),
            Text(str(booking['service']), style: designTitleStyle(22, color: Colors.white)),
            Text('${_providerName(state.data!, booking)} · Confirmed', style: sansStyle(14.5, color: Colors.white)),
          ])),
        ]),
        const Gap(14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: designLime, foregroundColor: designForest,
            minimumSize: const Size(0, 44)),
          onPressed: open,
          child: const Text('View booking  →'),
        ),
        if (more > 0)
          TextButton(onPressed: () => context.go('/bookings'),
            child: Text(plural(more, 'more booking'), style: sansStyle(14, color: Colors.white))),
      ]),
    );
    // Pressing the card dips it slightly and darkens it; under reduced motion only the colour changes, instantly.
    // A drag that turns into a scroll cancels the press.
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: open,
        excludeFromSemantics: true, // the View booking button is the accessible way in
        child: AnimatedScale(
          scale: _pressed && !reduced ? .985 : 1,
          duration: reduced ? Duration.zero : Motion.press,
          curve: Motion.easeOut,
          child: card,
        ),
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({required this.provider, this.lastBooked});
  final Json provider;
  final String? lastBooked;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final kind = kindOf(provider);
    final from = lowestPrice(provider);
    final services = servicesOf(provider);
    final id = provider['id'] as String;
    return Material(
      color: p.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/provider/$id'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Hero(tag: 'provider-$id', child: Tile(kind.icon, tone: kind.tone, size: 48)),
              const Gap(12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(provider['name'] as String, style: serifStyle(19, height: 1.2)),
                  const Gap(2),
                  Muted([kind.label == 'Vets' ? 'Vet' : kind.label, if (truthy(provider['address'])) provider['address']].join(', '), size: 14),
                ]),
              ),
              SaveToggle(saved: provider['saved'] == true, label: provider['name'] as String, size: 40, onPressed: () => state.toggleSavedProvider(id)),
            ]),
            const Gap(12),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (from != null) StatusChip('From ${_price(from)}', tone: kind.tone),
              Muted(plural(services.length, 'service'), size: 13.8),
              if (lastBooked != null) Muted('Last booked ${formatDate(lastBooked!, 'short')}', size: 13.8),
            ]),
            const Gap(12),
            Row(children: [
              Btn('Book a visit', icon: 'calendar', small: true, style: BtnStyle.primary, semanticLabel: 'Book a visit with ${provider['name']}', onPressed: () => bookVisit(context, provider)),
              const Gap(8),
              Btn('Details', small: true, semanticLabel: 'Details for ${provider['name']}', onPressed: () => context.go('/provider/$id')),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ---------- one provider ----------

class ProviderScreen extends StatelessWidget {
  const ProviderScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final data = state.data!;
    final provider = providerById(data, id);
    if (provider == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const BackLink('Services', '/services'),
        EmptyState(title: 'This provider is no longer here', body: 'It was deleted, perhaps in another tab.', actionLabel: 'Back to Services', icon: 'left', onAction: () => context.go('/services')),
      ]);
    }
    final kind = kindOf(provider);
    final services = servicesOf(provider);
    final bookings = listOf(data, 'bookings').where((b) => b['providerId'] == id).toList()
      ..sort((a, b) => '${b['date']}${b['time']}'.compareTo('${a['date']}${a['time']}'));
    final narrow = isNarrow(context);
    final address = str(provider['address']), phone = str(provider['phone']), website = str(provider['website']), hours = str(provider['hours']);

    final head = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Hero(tag: 'provider-$id', child: Tile(kind.icon, tone: kind.tone, size: narrow ? 56 : 72)),
      const Gap(16),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H1(provider['name'] as String),
          const Gap(4),
          Lede([kind.label == 'Vets' ? 'Vet' : kind.label, if (hours.isNotEmpty) hours].join(', ')),
        ]),
      ),
      SaveToggle(saved: provider['saved'] == true, label: provider['name'] as String, onPressed: () => state.toggleSavedProvider(id)),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BackLink('Services', '/services'),
      head,
      const Gap(16),
      Wrap(spacing: 10, runSpacing: 10, children: [
        Btn('Book a visit', icon: 'calendar', style: BtnStyle.primary, onPressed: () => bookVisit(context, provider)),
        if (phone.isNotEmpty) Btn('Call', icon: 'phone', onPressed: () => state.browser.openUrl('tel:${phone.replaceAll(RegExp(r'[^\d+]'), '')}')),
        if (website.isNotEmpty) Btn('Website', icon: 'globe', onPressed: () => state.browser.openUrl(websiteUrl(website))),
        if (address.isNotEmpty) Btn('Directions', icon: 'pin', semanticLabel: 'Directions, opens OpenStreetMap in a new tab', onPressed: () => state.browser.openUrl(mapsUrl(provider))),
        Btn('Edit', icon: 'edit', onPressed: () => editProvider(context, provider)),
      ]),
      const Gap(28),
      LayoutBuilder(builder: (context, box) {
        final services0 = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionHead('Services'),
          if (services.isEmpty)
            const Muted('No services saved yet. Edit the provider to add what they offer, with times and prices.')
          else
            for (final service in services)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(service['name'] as String, style: sansStyle(16, weight: FontWeight.w700)),
                      if (service['minutes'] != null) Muted('${service['minutes']} min', size: 14),
                    ]),
                  ),
                  if (service['price'] != null) ...[Text(_price(service['price'] as num), style: sansStyle(16, weight: FontWeight.w700)), const Gap(12)],
                  Btn('Book', small: true, semanticLabel: 'Book ${service['name']}', onPressed: () => bookVisit(context, provider, serviceId: service['id'] as String?)),
                ]),
              ),
        ]);
        final facts = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionHead('Details'),
          FactsList([
            if (address.isNotEmpty) ('Address', address),
            if (hours.isNotEmpty) ('Hours', hours),
            if (phone.isNotEmpty) ('Phone', phone),
            if (website.isNotEmpty) ('Website', website),
            if (address.isEmpty && hours.isEmpty && phone.isEmpty && website.isEmpty) ('Contact', 'Not saved yet'),
          ]),
          if (truthy(provider['notes'])) ...[const Gap(18), const H3('Your notes'), const Gap(6), Text(provider['notes'] as String, style: sansStyle(16))],
        ]);
        if (box.maxWidth < 860) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [services0, const Gap(28), facts]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: services0), const Gap(40), Expanded(flex: 2, child: facts)]);
      }),
      const Gap(28),
      SectionHead('Visits here', actions: [if (bookings.isNotEmpty) LinkBtn('All bookings', onPressed: () => context.go('/bookings'))]),
      if (bookings.isEmpty) Muted('No visits booked with ${provider['name']} yet.') else for (final booking in bookings.take(6)) BookingCard(booking: booking, compact: true),
    ]);
  }
}

// ---------- add or edit a provider ----------

Future<void> editProvider(BuildContext context, [Json? provider]) async {
  final router = GoRouter.of(context);
  final saved = await openEditor(context, ProviderEditor(provider: provider));
  final id = _lastSavedProvider;
  if (saved && provider == null && id != null) router.go('/provider/$id');
}

String? _lastSavedProvider;

class _ServiceRow {
  _ServiceRow([Json? s])
      : id = s?['id'] as String? ?? newId(),
        name = TextEditingController(text: str(s?['name'])),
        minutes = TextEditingController(text: s?['minutes'] == null ? '' : '${s!['minutes']}'),
        price = TextEditingController(text: s?['price'] == null ? '' : trimNumber(s!['price'] as num, 2));
  final String id;
  final TextEditingController name, minutes, price;
  void dispose() {
    name.dispose();
    minutes.dispose();
    price.dispose();
  }
}

class ProviderEditor extends StatefulWidget {
  const ProviderEditor({super.key, this.provider});
  final Json? provider;
  @override
  State<ProviderEditor> createState() => _ProviderEditorState();
}

class _ProviderEditorState extends State<ProviderEditor> {
  late final Json v = widget.provider ?? {};
  late String _kind = str(v['kind']).ifEmpty('vet');
  late final _c = {for (final key in ['name', 'address', 'phone', 'website', 'hours', 'notes']) key: TextEditingController(text: str(v[key]))};
  late final List<_ServiceRow> _services = [for (final s in servicesOf(widget.provider)) _ServiceRow(s)];

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final row in _services) {
      row.dispose();
    }
    super.dispose();
  }

  String? _submit() {
    final state = AppScope.read(context);
    final name = _c['name']!.text.trim();
    if (name.isEmpty) return 'Enter the provider’s name.';
    final services = <Json>[];
    for (final row in _services) {
      final serviceName = row.name.text.trim();
      final minutesText = row.minutes.text.trim(), priceText = row.price.text.trim();
      if (serviceName.isEmpty && minutesText.isEmpty && priceText.isEmpty) continue;
      if (serviceName.isEmpty) return 'Each service needs a name.';
      final minutes = minutesText.isEmpty ? null : int.tryParse(minutesText);
      if (minutesText.isNotEmpty && (minutes == null || minutes < 5 || minutes > 720)) return 'Enter $serviceName’s length in minutes, from 5 to 720.';
      final price = priceText.isEmpty ? null : num.tryParse(priceText.replaceAll(',', '.'));
      if (priceText.isNotEmpty && (price == null || price < 0)) return 'Enter $serviceName’s price as a number, or leave it empty.';
      services.add(compact({'id': row.id, 'name': serviceName, 'minutes': minutes, 'price': price}));
    }
    final website = _c['website']!.text.trim();
    if (website.isNotEmpty && (website.contains(' ') || !website.contains('.'))) return 'Enter the website as an address like example.com.';
    String text(String key) => _c[key]!.text.trim();
    final next = <String, dynamic>{
      ...v,
      'id': v['id'] ?? newId(),
      'name': name,
      'kind': _kind,
      'address': text('address'),
      'phone': text('phone'),
      'website': website,
      'hours': text('hours'),
      'notes': text('notes'),
      'services': services,
    };
    _lastSavedProvider = next['id'] as String;
    return state.saveProvider(next) ? null : (state.storageError ?? 'PawPal could not save this change.');
  }

  @override
  Widget build(BuildContext context) {
    final narrow = isNarrow(context);
    final p = context.pal;
    Widget input(String key, String label, {bool optional = true, String? hint, int max = 120, int lines = 1}) =>
        Field(label: label, optional: optional, child: Input(controller: _c[key]!, label: label, hint: hint, maxLength: max, lines: lines));
    Widget pair(Widget a, Widget b) => narrow ? Column(children: [a, const Gap(14), b]) : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const Gap(12), Expanded(child: b)]);
    const gap = Gap(14);
    return Editor(
      title: widget.provider == null ? 'Add a provider' : 'Edit ${widget.provider!['name']}',
      submitLabel: 'Save provider',
      wide: true,
      onSubmit: _submit,
      extras: [
        if (widget.provider != null)
          Btn('Delete', icon: 'trash', style: BtnStyle.danger, onPressed: () async {
            final navigator = Navigator.of(context);
            final router = GoRouter.of(context);
            final state = AppScope.read(context);
            final upcoming = listOf(state.data!, 'bookings').where((b) => b['providerId'] == v['id'] && b['status'] == 'booked').length;
            final deleted = await confirm(context,
                title: 'Delete ${v['name']}?',
                text: upcoming > 0
                    ? '${plural(upcoming, 'upcoming booking')} with them will be canceled and taken off Today. Past visits stay in your history.'
                    : 'Past visits stay in your history.',
                run: () => state.deleteProvider(v['id'] as String));
            if (deleted && navigator.mounted) {
              navigator.pop();
              router.go('/services');
            }
          }),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        pair(
          input('name', 'Name', optional: false, hint: 'Greenleaf Vet Clinic', max: 80),
          Field(label: 'Type', child: Select(label: 'Type', value: _kind, options: {for (final e in providerKinds.entries) e.key: e.key == 'vet' ? 'Vet' : e.value.label}, onChanged: (k) => setState(() => _kind = k))),
        ),
        gap,
        pair(input('address', 'Address', hint: 'Street and neighbourhood'), input('hours', 'Opening hours', hint: 'Mon–Sat, 8 AM–6 PM', max: 80)),
        gap,
        pair(input('phone', 'Phone', max: 40), input('website', 'Website', hint: 'example.com', max: 200)),
        const Gap(22),
        Text('Services and prices', style: serifStyle(18)),
        const Gap(4),
        const Muted('What you book with them. Prices are your own notes; PawPal takes no payments.', size: 14),
        const Gap(10),
        for (final (i, row) in _services.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: narrow
                    ? Column(children: [
                        Input(controller: row.name, label: 'Service ${i + 1} name', hint: 'Bath & brush', maxLength: 60),
                        const Gap(8),
                        Row(children: [
                          Expanded(child: Input(controller: row.minutes, label: 'Minutes', number: true, maxLength: 4)),
                          const Gap(8),
                          Expanded(child: Input(controller: row.price, label: 'Price', number: true, maxLength: 9)),
                        ]),
                      ])
                    : Row(children: [
                        Expanded(flex: 5, child: Input(controller: row.name, label: 'Service ${i + 1} name', hint: 'Bath & brush', maxLength: 60)),
                        const Gap(8),
                        Expanded(flex: 2, child: Input(controller: row.minutes, label: 'Minutes', hint: 'Minutes', number: true, maxLength: 4)),
                        const Gap(8),
                        Expanded(flex: 2, child: Input(controller: row.price, label: 'Price', hint: 'Price', number: true, maxLength: 9)),
                      ]),
              ),
              IconBtn('trash', label: 'Remove service ${i + 1}', quiet: true, onPressed: () => setState(() => _services.removeAt(i).dispose())),
            ]),
          ),
        Align(alignment: Alignment.centerLeft, child: Btn('Add a service', icon: 'plus', small: true, onPressed: () => setState(() => _services.add(_ServiceRow())))),
        const Gap(22),
        input('notes', 'Your notes', hint: 'They take breaks when Milo gets wiggly.', max: 600, lines: 3),
      ]),
    );
  }
}

// ---------- book a visit: choose, review, confirmed ----------

Future<void> bookVisit(BuildContext context, Json provider, {String? serviceId}) {
  final state = AppScope.read(context);
  if (state.visiblePets.isEmpty) return editPet(context);
  return openEditor(context, BookingFlow(provider: provider, serviceId: serviceId));
}

class BookingFlow extends StatefulWidget {
  const BookingFlow({super.key, required this.provider, this.serviceId});
  final Json provider;
  final String? serviceId;
  @override
  State<BookingFlow> createState() => _BookingFlowState();
}

class _BookingFlowState extends State<BookingFlow> {
  late final AppState state = AppScope.read(context);
  late final List<Json> _services = servicesOf(widget.provider);
  late String _petId = state.activePet?['id'] as String? ?? state.visiblePets.first['id'] as String;
  late String _serviceId = widget.serviceId ?? (_services.isEmpty ? 'other' : _services.first['id'] as String);
  late String _date = addDays(state.today, 1);
  String _time = '10:00';
  int _alert = 60;
  int _step = 0;
  String? _bookedId;
  final _other = TextEditingController(), _notes = TextEditingController(), _minutes = TextEditingController(text: '30'), _cost = TextEditingController();

  @override
  void dispose() {
    for (final c in [_other, _notes, _minutes, _cost]) {
      c.dispose();
    }
    super.dispose();
  }

  Json get _booking {
    final service = _services.where((s) => s['id'] == _serviceId).firstOrNull;
    return compact({
      'petId': _petId,
      'providerId': widget.provider['id'],
      'service': service?['name'] ?? _other.text.trim(),
      'minutes': service != null ? service['minutes'] : int.tryParse(_minutes.text.trim()),
      'price': service != null ? service['price'] : num.tryParse(_cost.text.trim().replaceAll(',', '.')),
      'date': _date,
      'time': _time,
      'notes': _notes.text.trim(),
    });
  }

  CareRow? get _conflict => bookingConflict(state.data!, _petId, _date, _time, (_booking['minutes'] as num?)?.toInt() ?? 30);

  String? _submit() {
    if (_step == 0) {
      if (_serviceId == 'other' && _other.text.trim().isEmpty) return 'Enter what you are booking.';
      if (!isDateKey(_date) || before(_date, state.today)) return 'Choose today or a later date.';
      if (_date == state.today && _time.compareTo(clockTime(state.now)) < 0) return 'That time has already passed today.';
      setState(() => _step = 1);
      return '';
    }
    if (_step == 1) {
      final id = state.book(_booking, alert: _alert < 0 ? null : _alert);
      if (id == null) return state.storageError ?? 'PawPal could not save this booking.';
      setState(() {
        _bookedId = id;
        _step = 2;
      });
      return '';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final p = context.pal;
    final pet = appState.petById(_petId);
    final b = _booking;
    final titles = ['Choose a time', 'Review booking', 'Booked'];
    final body = switch (_step) {
      0 => _choose(context, appState),
      1 => _review(context, pet, b),
      _ => _done(context, pet, b),
    };
    return Editor(
      title: titles[_step],
      submitLabel: ['Review booking', 'Confirm booking', 'Done'][_step],
      onSubmit: _submit,
      extras: [
        if (_step == 1) Btn('Back', icon: 'left', onPressed: () => setState(() => _step = 0)),
        if (_step == 2) ...[
          Btn('Add to calendar app', icon: 'download', onPressed: () {
            final booking = bookingById(appState.data!, _bookedId);
            if (booking == null) return;
            appState.browser.download('pawpal-${booking['date']}.ics', bookingIcs(booking, widget.provider, pet, appState.now), 'text/calendar');
          }),
          Btn('View on Today', onPressed: () {
            Navigator.of(context).pop(true);
            GoRouter.of(context).go('/today');
          }),
        ],
      ],
      body: AnimatedSwitcher(
        duration: appState.reducedMotion ? Duration.zero : Motion.content,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(position: Tween(begin: const Offset(.04, 0), end: Offset.zero).animate(animation), child: child),
        ),
        child: KeyedSubtree(key: ValueKey(_step), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_step < 2) ...[
            Row(children: [
              Tile(kindOf(widget.provider).icon, tone: kindOf(widget.provider).tone, size: 36),
              const Gap(10),
              Expanded(child: Text(widget.provider['name'] as String, style: sansStyle(16, weight: FontWeight.w700, color: p.ink))),
              Muted('Step ${_step + 1} of 2', size: 13.6),
            ]),
            const Gap(16),
          ],
          body,
        ])),
      ),
    );
  }

  Widget _choose(BuildContext context, AppState appState) {
    final p = context.pal;
    final pets = appState.visiblePets;
    final conflict = _conflict;
    final days = [for (var i = 0; i < 14; i++) addDays(appState.today, i)];
    const times = ['08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (pets.length > 1) ...[
        Choices(label: 'Pet', value: _petId, options: {for (final pet in pets) pet['id'] as String: pet['name'] as String}, onChanged: (v) => setState(() => _petId = v)),
        const Gap(16),
      ],
      Choices(
        label: 'Service',
        vertical: true,
        value: _serviceId,
        options: {
          for (final s in _services)
            s['id'] as String: [s['name'], if (s['minutes'] != null) '${s['minutes']} min', if (s['price'] != null) _price(s['price'] as num)].join(', '),
          'other': 'Something else',
        },
        onChanged: (v) => setState(() => _serviceId = v),
      ),
      if (_serviceId == 'other') ...[
        const Gap(10),
        Field(label: 'What are you booking?', child: Input(controller: _other, label: 'What are you booking?', hint: 'Dental cleaning', maxLength: 60, autofocus: true)),
        const Gap(10),
        Row(children: [
          Expanded(child: Field(label: 'Minutes', optional: true, child: Input(controller: _minutes, label: 'Minutes', number: true, maxLength: 4))),
          const Gap(10),
          Expanded(child: Field(label: 'Price', optional: true, child: Input(controller: _cost, label: 'Price', number: true, maxLength: 9))),
        ]),
      ],
      const Gap(18),
      Semantics(header: true, child: Text('Date', style: sansStyle(14.4, weight: FontWeight.w600))),
      const Gap(8),
      SizedBox(
        height: 72,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: days.length,
          separatorBuilder: (_, _) => const Gap(8),
          itemBuilder: (context, i) {
            final day = days[i];
            final on = day == _date;
            return Semantics(
              button: true,
              selected: on,
              label: formatDate(day, 'long'),
              excludeSemantics: true,
              onTap: () => setState(() => _date = day),
              child: PressScale(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _date = day),
                  child: AnimatedContainer(
                    duration: Motion.micro,
                    width: 58,
                    decoration: BoxDecoration(color: on ? p.pine : p.paper, border: Border.all(color: on ? p.pine : p.line), borderRadius: BorderRadius.circular(16)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(i == 0 ? 'Today' : formatDate(day, 'weekday'), style: sansStyle(12.5, color: on ? p.onPine : p.ink2)),
                      Text('${int.parse(day.substring(8))}', style: sansStyle(19, weight: FontWeight.w700, color: on ? p.onPine : p.ink)),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const Gap(8),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 260, child: DateInput(label: 'Another date', value: _date, first: appState.today, onChanged: (v) => setState(() => _date = v))),
      ),
      const Gap(18),
      Semantics(header: true, child: Text('Time', style: sansStyle(14.4, weight: FontWeight.w600))),
      const Gap(8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in times)
          if (_date != appState.today || t.compareTo(clockTime(appState.now)) > 0)
            FilterPill(formatTime(t), selected: _time == t, onTap: () => setState(() => _time = t)),
      ]),
      const Gap(8),
      Align(alignment: Alignment.centerLeft, child: SizedBox(width: 200, child: TimeInput(label: 'Another time', value: _time, onChanged: (v) => setState(() => _time = v)))),
      Grow(
        child: conflict == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: p.peach, borderRadius: BorderRadius.circular(14)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      PawIcon('warning', color: p.peachInk),
                      const Gap(10),
                      Expanded(
                        child: Text(
                          '${appState.petById(_petId)?['name']} already has ${conflict.reminder['title']} at ${formatTime(conflict.time)} that day. Pick another time, or keep both.',
                          style: sansStyle(15, color: p.peachInk),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
      ),
      const Gap(18),
      Field(label: 'Notes for the visit', optional: true, child: Input(controller: _notes, label: 'Notes for the visit', hint: 'Gentle with his back paws.', maxLength: 300, lines: 2)),
    ]);
  }

  Widget _review(BuildContext context, Json? pet, Json b) {
    final p = context.pal;
    final provider = widget.provider;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Avatar(pet, size: 48),
            const Gap(12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(str(pet?['name']), style: serifStyle(20)),
                Muted(_service(b), size: 14.4),
              ]),
            ),
            LinkBtn('Change', onPressed: () => setState(() => _step = 0)),
          ]),
          const Gap(14),
          FactsList([
            ('Provider', provider['name'] as String),
            ('Date and time', '${formatDate(b['date'] as String, 'long')} at ${formatTime(b['time'] as String)}'),
            if (b['price'] != null) ('Price', '${_price(b['price'] as num)}, paid to the provider'),
            if (truthy(b['notes'])) ('Notes', b['notes'] as String),
          ]),
        ]),
      ),
      const Gap(18),
      Field(
        label: 'Reminder',
        child: Select(label: 'Reminder', value: _alert, options: alertChoices, onChanged: (v) => setState(() => _alert = v)),
      ),
      const Gap(8),
      Muted(
        'The visit goes on Today and the calendar. '
        '${state.settings['alerts'] == true ? 'PawPal shows an alert while it is open.' : 'Turn on alerts in Settings to be notified while PawPal is open.'} '
        'Confirm the booking with ${provider['name']} yourself: PawPal does not contact them.',
        size: 14,
      ),
    ]);
  }

  Widget _done(BuildContext context, Json? pet, Json b) {
    final p = context.pal;
    return Column(children: [
      const Gap(6),
      DrawnCheck(size: 84, label: 'Booked'),
      const Gap(14),
      Text('${pet?['name']}’s ${b['service']} is on Today', textAlign: TextAlign.center, style: serifStyle(22, height: 1.2)),
      const Gap(6),
      Text('${formatDate(b['date'] as String, 'long')} at ${formatTime(b['time'] as String)}, ${widget.provider['name']}.',
          textAlign: TextAlign.center, style: sansStyle(16, color: p.ink2)),
      const Gap(8),
      SizedBox(width: 260, child: PawTrail(color: p.forest.withValues(alpha: .7))),
    ]);
  }
}

// ---------- My bookings ----------

class BookingsScreen extends StatelessWidget {
  const BookingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final data = state.data!;
    final all = listOf(data, 'bookings').where((b) => state.petById(b['petId'] as String?) != null).toList();
    String status(Json b) => bookingStatus(b, state.today, state.now);
    int byTime(Json a, Json b) => '${a['date']}${a['time']}'.compareTo('${b['date']}${b['time']}');
    final today = all.where((b) => status(b) == 'today').toList()..sort(byTime);
    final upcoming = all.where((b) => status(b) == 'upcoming').toList()..sort(byTime);
    final check = all.where((b) => status(b) == 'past').toList()..sort(byTime);
    final history = all.where((b) => const ['completed', 'canceled'].contains(status(b))).toList()..sort((a, b) => byTime(b, a));
    Widget section(String title, List<Json> list, {String? note}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Gap(10),
          SectionHead(title),
          if (note != null) ...[Muted(note, size: 14.4), const Gap(8)],
          for (final booking in list) BookingCard(booking: booking),
          const Gap(16),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BackLink('Services', '/services'),
      PageHead('My bookings',
          lede: 'Visits you arranged with your providers. Upcoming ones are on Today and the calendar.',
          actions: [Btn('Book a visit', icon: 'plus', style: BtnStyle.primary, onPressed: () => context.go('/services'))]),
      if (all.isEmpty)
        EmptyState(
          title: 'No bookings yet',
          body: 'Open a provider and choose Book a visit. The visit appears on Today with a reminder.',
          pet: state.activePet,
          actionLabel: 'Go to Services',
          icon: 'services',
          onAction: () => context.go('/services'),
        ),
      if (check.isNotEmpty) section('Did these happen?', check, note: 'Mark them done to keep your history accurate, or cancel them.'),
      if (today.isNotEmpty) section('Today', today),
      if (upcoming.isNotEmpty) section('Upcoming', upcoming),
      if (history.isNotEmpty) section('History', history),
    ]);
  }
}


class BookingDetailScreen extends StatelessWidget {
  const BookingDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final data = state.data!;
    final booking = bookingById(data, id);
    if (booking == null) {
      return const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DesignBack('Services', '/services'),
        H1('Booking unavailable'),
        Muted('This booking is no longer saved.'),
      ]);
    }
    final provider = providerById(data, booking['providerId'] as String?);
    final pet = state.petById(booking['petId'] as String?);
    final kind = kindOf(provider);
    final start = bookingStart(booking);
    final minutes = (booking['minutes'] as num?)?.toInt();
    final time = formatTime(clockTime(start));
    final status = bookingStatus(booking, state.today, state.now);
    final service = provider == null ? null : servicesOf(provider)
        .where((item) => item['id'] == booking['serviceId'] || item['name'] == booking['service'])
        .firstOrNull;
    final description = str(booking['notes']).isNotEmpty ? str(booking['notes']) : str(service?['notes']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const DesignBack('Services', '/services'),
      const DesignHeader('Booking details'),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: designForest, borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DecoratedBox(
            decoration: BoxDecoration(color: designLime, borderRadius: BorderRadius.circular(30)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 20),
              child: Text(switch (status) {
                'completed' => 'Completed', 'canceled' => 'Canceled',
                'past' => 'Needs an update', _ => 'Confirmed',
              }, style: sansStyle(13, weight: FontWeight.w700, color: designForest)),
            ),
          ),
          const Gap(18),
          H1(str(booking['service']), size: 32, color: Colors.white),
          const Gap(10),
          Text(formatDate(booking['date'] as String), style: sansStyle(18, weight: FontWeight.w700, color: Colors.white)),
          Text(minutes == null ? time : '$time – ${formatTime(clockTime(start.add(Duration(minutes: minutes))))}',
            style: sansStyle(16, color: Colors.white)),
        ]),
      ),
      const Gap(20),
      DesignRow(kind.icon, _providerName(data, booking), tone: kind.tone,
        detail: [kind.label, str(provider?['address'])].where((s) => s.isNotEmpty).join(' · '),
        onTap: provider == null ? null : () => context.push('/provider/${Uri.encodeComponent(provider['id'] as String)}')),
      if (pet != null) ...[
        const Gap(10),
        DesignRow('paw', str(pet['name']),
          detail: [str(pet['breed']), ageText(pet['birthday'] as String?, state.today)].where((s) => s.isNotEmpty).join(' · '),
          onTap: () => context.push('/pet/${Uri.encodeComponent(pet['id'] as String)}')),
      ],
      if (description.isNotEmpty) ...[const Gap(28), const H2('What’s included'), const Gap(10), Muted(description)],
      const Gap(24),
      BookingCard(booking: booking, actionsOnly: true),
      const Gap(10),
      Btn('Back to services', style: BtnStyle.primary, large: true, onPressed: () => context.go('/services')),
    ]);
  }
}

class BookingCard extends StatelessWidget {
  const BookingCard({super.key, required this.booking, this.compact = false, this.actionsOnly = false});
  final Json booking;
  final bool compact, actionsOnly;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final data = state.data!;
    final provider = providerById(data, booking['providerId'] as String?);
    final pet = state.petById(booking['petId'] as String?);
    final status = bookingStatus(booking, state.today, state.now);
    final id = booking['id'] as String;
    final date = booking['date'] as String;
    final kind = kindOf(provider);
    final (label, tone, icon) = switch (status) {
      'completed' => ('Completed', 'mint', 'check'),
      'canceled' => ('Canceled', 'paper', 'close'),
      'past' => ('Needs an update', 'peach', 'warning'),
      _ => ('On Today’s timeline', 'butter', 'calendar'),
    };
    final open = status == 'today' || status == 'upcoming';
    return AnimatedOpacity(
      duration: Motion.content,
      opacity: status == 'canceled' ? .7 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!actionsOnly) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Tile(kind.icon, tone: kind.tone, size: 44),
            const Gap(12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(_providerName(data, booking), style: sansStyle(16.5, weight: FontWeight.w700)),
                  StatusChip(label, tone: tone, icon: icon),
                ]),
                const Gap(2),
                Text([str(pet?['name']), _service(booking), if (booking['price'] != null) _price(booking['price'] as num)].where((s) => s.isNotEmpty).join(', '), style: sansStyle(15, color: p.ink)),
                Text(
                  '${formatDate(date, 'long')} at ${formatTime(booking['time'] as String)}${open ? ' (${relativeDay(date, state.today)})' : ''}',
                  style: sansStyle(14.4, color: p.ink2),
                ),
                if (truthy(booking['notes']) && !compact) Padding(padding: const EdgeInsets.only(top: 4), child: Text(booking['notes'] as String, style: sansStyle(14.4))),
              ]),
            ),
          ]),
          if (!compact || open || status == 'past') ...[
            const Gap(12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (!actionsOnly) Btn('View booking', small: true, onPressed: () => context.push('/booking/${Uri.encodeComponent(id)}')),
              if (open || status == 'past') Btn('Mark done', icon: 'check', small: true, onPressed: () => completeVisit(context, booking)),
              if (open) Btn('Reschedule', icon: 'move', small: true, onPressed: () => openEditor(context, RescheduleEditor(booking: booking))),
              if (open)
                Btn('Add to calendar app', icon: 'download', small: true, onPressed: () => state.browser.download('pawpal-$date.ics', bookingIcs(booking, provider, pet, state.now), 'text/calendar')),
              if (open && truthy(provider?['address'])) Btn('Directions', icon: 'pin', small: true, onPressed: () => state.browser.openUrl(mapsUrl(provider!))),
              if (open || status == 'past')
                Btn('Cancel', icon: 'close', small: true, style: BtnStyle.danger, onPressed: () => confirm(context,
                    title: 'Cancel this booking?',
                    text: 'It is taken off Today and kept in your history. Tell ${_providerName(data, booking)} yourself: PawPal does not contact them.',
                    label: 'Cancel booking',
                    run: () => state.cancelBooking(id))),
              if (!open && status != 'past' && provider != null) Btn('Book again', icon: 'calendar', small: true, onPressed: () => bookVisit(context, provider)),
              if (!open && status != 'past')
                Btn('Remove', icon: 'trash', small: true, onPressed: () => confirm(context, title: 'Remove from history?', text: 'This visit is deleted from your history.', label: 'Remove', run: () => state.deleteBooking(id))),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// "Mark done", with the option to record the price as an expense.
Future<void> completeVisit(BuildContext context, Json booking) => openEditor(context, _CompleteVisit(booking: booking));

class _CompleteVisit extends StatefulWidget {
  const _CompleteVisit({required this.booking});
  final Json booking;
  @override
  State<_CompleteVisit> createState() => _CompleteVisitState();
}

class _CompleteVisitState extends State<_CompleteVisit> {
  late bool _expense = (widget.booking['price'] as num? ?? 0) > 0 && widget.booking['expenseId'] == null;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.read(context);
    final price = widget.booking['price'] as num?;
    return Editor(
      title: 'Mark the visit done',
      submitLabel: 'Mark done',
      extras: [Btn('Not yet', onPressed: () => Navigator.of(context).pop())],
      onSubmit: () => state.completeBooking(widget.booking['id'] as String, addExpense: _expense) ? null : (state.storageError ?? 'PawPal could not save this change.'),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${widget.booking['service']} on ${formatDate(widget.booking['date'] as String, 'long')}.'),
        if (price != null && price > 0 && widget.booking['expenseId'] == null) ...[
          const Gap(10),
          CheckRow(value: _expense, label: 'Add ${_price(price)} to expenses', onChanged: (v) => setState(() => _expense = v)),
        ],
      ]),
    );
  }
}

class RescheduleEditor extends StatefulWidget {
  const RescheduleEditor({super.key, required this.booking});
  final Json booking;
  @override
  State<RescheduleEditor> createState() => _RescheduleEditorState();
}

class _RescheduleEditorState extends State<RescheduleEditor> {
  late String _date = widget.booking['date'] as String, _time = widget.booking['time'] as String;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final b = widget.booking;
    final conflict = bookingConflict(state.data!, b['petId'] as String, _date, _time, (b['minutes'] as num?)?.toInt() ?? 30, ignoreReminderId: b['reminderId'] as String?);
    return Editor(
      title: 'Pick a new time',
      submitLabel: 'Move booking',
      onSubmit: () {
        if (!isDateKey(_date) || before(_date, state.today)) return 'Choose today or a later date.';
        if (_date == b['date'] && _time == b['time']) return 'Choose a different date or time.';
        return state.rescheduleBooking(b['id'] as String, _date, _time) ? null : (state.storageError ?? 'PawPal could not save this change.');
      },
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Muted('${b['service']} at ${_providerName(state.data!, b)}, now ${formatDate(b['date'] as String, 'long')} at ${formatTime(b['time'] as String)}.', size: 15),
        const Gap(14),
        Row(children: [
          Expanded(child: Field(label: 'Date', child: DateInput(label: 'Date', value: _date, first: state.today, onChanged: (v) => setState(() => _date = v)))),
          const Gap(12),
          Expanded(child: Field(label: 'Time', child: TimeInput(label: 'Time', value: _time, onChanged: (v) => setState(() => _time = v)))),
        ]),
        if (conflict != null) ...[
          const Gap(12),
          Semantics(
            liveRegion: true,
            child: Text('${state.petById(b['petId'] as String?)?['name']} already has ${conflict.reminder['title']} at ${formatTime(conflict.time)} that day.',
                style: sansStyle(15, color: p.overdue, weight: FontWeight.w600)),
          ),
        ],
        const Gap(10),
        const Muted('The reminder on Today moves with it. Let the provider know yourself.', size: 14),
      ]),
    );
  }
}
