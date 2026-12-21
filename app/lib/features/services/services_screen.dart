import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../core/format/formatters.dart';
import '../../core/media/cloudinary.dart';
import '../../core/media/image_upload_field.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/repos/summaries_repo.dart';
import '../../data/session.dart';
import '../../domain/metrics.dart';
import '../../shell/app_shell.dart';
import '../../shell/overlays.dart';

/// Galería base de servicios (Cloudinary `agendalo/base/*`, ver Créditos).
final servicePhotos = [
  for (final n in ['svc-corte', 'svc-corte-barba', 'svc-barba', 'svc-cejas', 'svc-tinte', 'svc-manicure', 'svc-masaje', 'svc-facial']) baseImage(n),
];

/// ¿La foto es de la galería base (incluye datos viejos `assets/img/...`)?
bool isBasePhoto(String? p) => servicePhotos.contains(cloudinaryPath(p));

class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});

  @override
  ConsumerState<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends ConsumerState<ServicesScreen> {
  String _tab = 'servicios';

  @override
  Widget build(BuildContext context) {
    final bp = Bp.of(context);
    return PageFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 12, children: [
          SegmentedTabs<String>(
            tabs: const [('servicios', 'Servicios'), ('extras', 'Extras con costo')],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          AureaButton.gold(
            icon: AI.plus,
            label: _tab == 'servicios' ? 'Nuevo servicio' : 'Nuevo extra',
            onPressed: () => _tab == 'servicios' ? _editService(context, null) : _editAddon(context, null),
          ),
        ]).reveal(0),
        AnimatedSwitcher(
          duration: Motion.long,
          switchInCurve: Motion.gem,
          child: _tab == 'servicios' ? _servicesGrid(bp) : _addonsList(),
        ),
      ]),
    );
  }

  Widget _servicesGrid(Bp bp) {
    final async = ref.watch(servicesProvider);
    final map = ref.watch(summariesProvider).value ?? const {};
    final by = sumMaps(dailySeries(map, DateTime.now(), 30).map((d) => d.byService));
    return AsyncValueView<List<Service>>(
      key: const ValueKey('s'),
      value: async,
      onRetry: () => ref.invalidate(servicesProvider),
      isEmpty: (l) => l.isEmpty,
      empty: EmptyView(
        icon: AI.scissors,
        title: 'Tu catálogo está vacío',
        message: 'Agrega los servicios que ofreces con su precio y duración.',
        actionLabel: 'Nuevo servicio',
        onAction: () => _editService(context, null),
      ),
      data: (list) {
        final sorted = [...list]..sort((a, b) => a.active == b.active ? a.name.compareTo(b.name) : (a.active ? -1 : 1));
        return GridCols(
          cols: bp.pick(1, sm: 2, lg: 3, xl: 4),
          gap: 20,
          children: [
            for (final (i, s) in sorted.indexed)
              _ServiceCard(service: s, income30: (by[s.id] ?? 0).toInt(), onEdit: () => _editService(context, s)).reveal(i),
          ],
        );
      },
    );
  }

  Widget _addonsList() {
    final c = context.au;
    final async = ref.watch(addonsProvider);
    return AsyncValueView<List<Addon>>(
      key: const ValueKey('a'),
      value: async,
      onRetry: () => ref.invalidate(addonsProvider),
      isEmpty: (l) => l.isEmpty,
      empty: EmptyView(
        icon: AI.plus,
        title: 'Sin extras',
        message: 'Los extras se suman al servicio con costo adicional: mascarilla, diseño, cera…',
        actionLabel: 'Nuevo extra',
        onAction: () => _editAddon(context, null),
      ),
      data: (list) => AureaCard(
        padding: EdgeInsets.zero,
        clip: true,
        child: DenseTable(
          columns: const [
            DenseColumn('Extra', flex: 3),
            DenseColumn('Precio', numeric: true),
            DenseColumn('Tiempo extra', numeric: true),
            DenseColumn('Estado'),
          ],
          rows: [
            for (final a in list)
              [
                Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('+${formatCop(a.price)}', style: const TextStyle(fontFeatures: AureaText.tabular)),
                Text(a.extraMinutes == 0 ? '—' : '+${a.extraMinutes} min', style: TextStyle(color: c.ink2)),
                Align(alignment: Alignment.centerLeft, child: StatusChip(a.active ? 'Activo' : 'Pausado', tone: a.active ? Tone.ok : Tone.muted)),
              ],
          ],
          onRowTap: (i) => _editAddon(context, list[i]),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ FORMULARIOS

  void _editService(BuildContext context, Service? s) {
    showAureaModal(context, eyebrow: 'Servicios', title: s == null ? 'Nuevo servicio' : 'Editar servicio', maxWidth: 620, builder: (_) => _ServiceForm(service: s));
  }

  void _editAddon(BuildContext context, Addon? a) {
    showAureaModal(context, eyebrow: 'Extras', title: a == null ? 'Nuevo extra' : 'Editar extra', builder: (_) => _AddonForm(addon: a));
  }
}

class _ServiceCard extends ConsumerStatefulWidget {
  const _ServiceCard({required this.service, required this.income30, required this.onEdit});
  final Service service;
  final int income30;
  final VoidCallback onEdit;

  @override
  ConsumerState<_ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends ConsumerState<_ServiceCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final s = widget.service;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedOpacity(
        duration: Motion.medium,
        opacity: s.active ? 1 : .6,
        child: AureaCard(
          padding: EdgeInsets.zero,
          hover: true,
          clip: true,
          onTap: widget.onEdit,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(fit: StackFit.expand, children: [
                TintedPhoto(s.photo ?? '', hovering: _hover, semanticLabel: s.name),
                Positioned(
                  top: 10,
                  left: 10,
                  child: StatusChip(s.active ? 'Activo' : 'Pausado', tone: s.active ? Tone.ok : Tone.muted),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.name, style: context.at.d(24, height: 1.15)),
                if (s.description.isNotEmpty)
                  Text(s.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.muted)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Text(formatCop(s.price), style: context.at.d(22, color: c.gold))),
                  StatusChip(formatDuration(s.duration), dot: false),
                ]),
                const SizedBox(height: 10),
                Divider(color: c.line, height: 1),
                const SizedBox(height: 10),
                Row(children: [
                  AIcon(AI.repeat, size: 14, color: c.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.rebookDays == null ? 'Volver: según el negocio' : 'Volver en ${s.rebookDays} días',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ),
                  Text('30 d: ${shortNumber(widget.income30)}', style: TextStyle(fontSize: 12, color: c.ink2, fontFeatures: AureaText.tabular)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ServiceForm extends ConsumerStatefulWidget {
  const _ServiceForm({this.service});
  final Service? service;

  @override
  ConsumerState<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends ConsumerState<_ServiceForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.service?.name);
  late final _desc = TextEditingController(text: widget.service?.description);
  late final _price = TextEditingController(text: widget.service == null ? '' : formatThousands(widget.service!.price));
  late int _duration = widget.service?.duration ?? 30;
  late int? _rebook = widget.service?.rebookDays;
  late String? _photo = widget.service?.photo ?? servicePhotos.first;
  late bool _active = widget.service?.active ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final s = Service(
      id: widget.service?.id ?? '',
      name: _name.text.trim(),
      price: parseCop(_price.text) ?? 0,
      duration: _duration,
      rebookDays: _rebook,
      active: _active,
      photo: _photo,
      description: _desc.text.trim(),
    );
    try {
      await CatalogRepo(requireBiz(ref)).saveService(s, isNew: widget.service == null);
      if (!mounted) return;
      Navigator.pop(context);
      showToast(widget.service == null ? 'Servicio creado.' : 'Servicio actualizado.', tone: Tone.ok);
    } catch (e) {
      showToast('No se pudo guardar: $e', tone: Tone.bad);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final biz = ref.watch(businessProvider).value;
    return ModalBody(
      actions: [
        if (widget.service != null)
          AureaButton(
            icon: AI.trash,
            label: 'Eliminar',
            foreground: c.bad,
            onPressed: () async {
              final ok = await confirmDialog(context,
                  title: 'Eliminar servicio',
                  message: 'Las citas pasadas conservan su información. Si solo quieres dejar de ofrecerlo, desactívalo.',
                  confirmLabel: 'Eliminar',
                  danger: true);
              if (!ok || !context.mounted) return;
              await CatalogRepo(requireBiz(ref)).deleteService(widget.service!.id);
              if (context.mounted) Navigator.pop(context);
              showToast('Servicio eliminado.', tone: Tone.info);
            },
          ),
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(label: 'Guardar', icon: AI.check, loading: _saving, onPressed: _save),
      ],
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GlowTextField(label: 'Nombre', icon: AI.scissors, controller: _name, validator: (v) => Validators.required(v, 'Ponle nombre al servicio')),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            Expanded(
              child: GlowTextField(
                label: 'Precio',
                icon: AI.cash,
                prefixText: r'$ ',
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: const [CopInputFormatter()],
                validator: (v) => (parseCop(v) ?? 0) <= 0 ? 'Escribe el precio' : null,
              ),
            ),
            Expanded(child: GlowTextField(label: 'Descripción corta', controller: _desc)),
          ]),
          const SizedBox(height: 20),
          FormSection(
            label: 'Duración',
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final d in const [15, 20, 30, 45, 60, 75, 90, 120])
                SelectTile(dense: true, label: formatDuration(d), selected: _duration == d, onTap: () => setState(() => _duration = d)),
            ]),
          ),
          FormSection(
            label: 'Sugerir volver después de',
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              SelectTile(
                dense: true,
                label: 'Según el negocio${biz?.rebookDaysOverride != null ? ' (${biz!.rebookDaysOverride} d)' : ''}',
                selected: _rebook == null,
                onTap: () => setState(() => _rebook = null),
              ),
              for (final d in {7, 10, 15, 21, 30, 45, 60, ...?biz?.rebookOptions}.toList()..sort())
                SelectTile(dense: true, label: '$d días', selected: _rebook == d, onTap: () => setState(() => _rebook = d)),
            ]),
          ),
          FormSection(
            label: 'Foto',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ImageUploadField(
                value: isBasePhoto(_photo) ? null : _photo,
                folder: uploadFolder(requireBiz(ref), 'services'),
                onChanged: (url) => setState(() => _photo = url ?? servicePhotos.first),
                hint: 'Sube una foto propia o elige una de la galería.',
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: servicePhotos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final p = servicePhotos[i];
                    final sel = p == cloudinaryPath(_photo);
                    return GestureDetector(
                      onTap: () => setState(() => _photo = p),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: AnimatedContainer(
                          duration: Motion.fast,
                          width: 96,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: sel ? c.gold1 : Colors.transparent, width: 2),
                          ),
                          child: TintedPhoto(p, radius: 10),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ]),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _active,
            onChanged: (v) => setState(() => _active = v),
            title: const Text('Disponible para agendar'),
            subtitle: Text('Si lo pausas, no aparece en nuevas citas ni en tu link.', style: TextStyle(fontSize: 12, color: c.muted)),
          ),
        ]),
      ),
    );
  }
}

class _AddonForm extends ConsumerStatefulWidget {
  const _AddonForm({this.addon});
  final Addon? addon;

  @override
  ConsumerState<_AddonForm> createState() => _AddonFormState();
}

class _AddonFormState extends ConsumerState<_AddonForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.addon?.name);
  late final _price = TextEditingController(text: widget.addon == null ? '' : formatThousands(widget.addon!.price));
  late int _minutes = widget.addon?.extraMinutes ?? 0;
  late bool _active = widget.addon?.active ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return ModalBody(
      actions: [
        if (widget.addon != null)
          AureaButton(
            icon: AI.trash,
            label: 'Eliminar',
            foreground: c.bad,
            onPressed: () async {
              await CatalogRepo(requireBiz(ref)).deleteAddon(widget.addon!.id);
              if (context.mounted) Navigator.pop(context);
              showToast('Extra eliminado.', tone: Tone.info);
            },
          ),
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(
          label: 'Guardar',
          icon: AI.check,
          loading: _saving,
          onPressed: () async {
            if (!_form.currentState!.validate()) return;
            setState(() => _saving = true);
            try {
              await CatalogRepo(requireBiz(ref)).saveAddon(
                Addon(id: widget.addon?.id ?? '', name: _name.text.trim(), price: parseCop(_price.text) ?? 0, extraMinutes: _minutes, active: _active),
                isNew: widget.addon == null,
              );
              if (context.mounted) Navigator.pop(context);
              showToast('Extra guardado.', tone: Tone.ok);
            } catch (e) {
              showToast('No se pudo guardar: $e', tone: Tone.bad);
            } finally {
              if (mounted) setState(() => _saving = false);
            }
          },
        ),
      ],
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          GlowTextField(label: 'Nombre', icon: AI.plus, controller: _name, hint: 'Ej: Mascarilla negra', validator: (v) => Validators.required(v, 'Ponle nombre al extra')),
          GlowTextField(
            label: 'Precio adicional',
            icon: AI.cash,
            prefixText: r'$ ',
            controller: _price,
            keyboardType: TextInputType.number,
            inputFormatters: const [CopInputFormatter()],
            validator: (v) => (parseCop(v) ?? 0) <= 0 ? 'Escribe el precio' : null,
          ),
          FormSection(
            label: 'Tiempo adicional',
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in const [0, 5, 10, 15, 20, 30])
                SelectTile(dense: true, label: m == 0 ? 'Ninguno' : '+$m min', selected: _minutes == m, onTap: () => setState(() => _minutes = m)),
            ]),
          ),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _active, onChanged: (v) => setState(() => _active = v), title: const Text('Disponible')),
        ]),
      ),
    );
  }
}
