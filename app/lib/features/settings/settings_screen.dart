import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/booking_link.dart';
import '../../core/format/formatters.dart';
import '../../core/media/cloudinary.dart';
import '../../core/media/image_upload_field.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/models/models.dart';
import '../../data/repos/catalog_repo.dart';
import '../../data/session.dart';
import '../../shell/app_shell.dart';
import '../../shell/overlays.dart';
import '../../shell/theme_mode.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(businessProvider);
    return PageFrame(
      child: AsyncValueView<Business?>(
        value: async,
        onRetry: () => ref.invalidate(businessProvider),
        isEmpty: (b) => b == null,
        empty: const EmptyView(icon: AI.store, title: 'Sin negocio', message: 'Tu cuenta no tiene un negocio asociado.'),
        data: (b) => _SettingsBody(key: ValueKey(b!.id), biz: b),
      ),
    );
  }
}

class _SettingsBody extends ConsumerStatefulWidget {
  const _SettingsBody({super.key, required this.biz});
  final Business biz;

  @override
  ConsumerState<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends ConsumerState<_SettingsBody> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.biz.name);
  late final _phone = TextEditingController(
    text: widget.biz.whatsapp == null ? '' : formatPhoneDigits(widget.biz.whatsapp!.replaceFirst('+57', '')),
  );
  late final _address = TextEditingController(text: widget.biz.address);
  late Set<int> _options = {...widget.biz.rebookOptions};
  late int? _override = widget.biz.rebookDaysOverride;
  late String? _logo = widget.biz.logo;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await CatalogRepo(widget.biz.id).updateBusiness({
        'name': _name.text.trim(),
        'whatsapp': normalizeColombianMobile(_phone.text),
        'address': _address.text.trim(),
        'rebookOptions': (_options.toList()..sort()),
        'rebookDaysOverride': _override,
        'logo': _logo,
      });
      showToast('Ajustes guardados.', tone: Tone.ok);
    } catch (e) {
      showToast('No se pudo guardar: $e', tone: Tone.bad);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final link = bookingLink(widget.biz.slug);
    final categoryDays = ref.watch(categoryRebookDaysProvider);
    final dark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
        GoldEdgeCard(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Wrap(spacing: 16, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.spaceBetween, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                const Eyebrow('Tu link de reservas'),
                const SizedBox(height: 4),
                GoldText(link.replaceFirst('https://', ''), style: context.at.d(26, weight: FontWeight.w600)),
                Text('Compártelo en tu WhatsApp, Instagram o en un QR en el local.', style: TextStyle(color: c.muted, fontSize: 13)),
              ]),
              Wrap(spacing: 8, children: [
                AureaButton(
                  icon: AI.copy,
                  label: 'Copiar',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    showToast('Link copiado.', tone: Tone.ok);
                  },
                ),
                AureaButton.gold(
                  icon: AI.chat,
                  label: 'Compartir',
                  onPressed: () => openWhatsApp('', 'Agenda tu cita en ${widget.biz.name}: $link'),
                ),
              ]),
            ]),
          ),
        ).reveal(0),
        SplitRow(
          leftFlex: 1,
          breakAt: 1100,
          left: AureaCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              const CardTitle(eyebrow: 'Negocio', title: 'Datos del negocio', bottom: 0),
              FormSection(
                label: 'Logo',
                child: ImageUploadField(
                  value: _logo,
                  folder: uploadFolder(widget.biz.id, 'logo'),
                  onChanged: (url) => setState(() => _logo = url),
                  hint: 'Cuadrado, idealmente 512 × 512. Se guarda al pulsar "Guardar ajustes".',
                ),
              ),
              GlowTextField(label: 'Nombre', icon: AI.store, controller: _name, validator: (v) => Validators.required(v, 'El nombre es obligatorio')),
              GlowTextField(
                label: 'WhatsApp',
                icon: AI.chat,
                prefixText: '+57 ',
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: const [ColombianPhoneFormatter()],
                validator: Validators.phone,
              ),
              GlowTextField(label: 'Dirección', icon: AI.home, controller: _address),
              Row(children: [
                Text('ESTADO', style: context.at.label),
                const SizedBox(width: 8),
                StatusChip(widget.biz.status == 'active' ? 'Activo' : 'Periodo de prueba · quedan ${widget.biz.trialDaysLeft()} días', tone: widget.biz.status == 'active' ? Tone.ok : Tone.gold),
              ]),
            ]),
          ).reveal(1),
          right: AureaCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const CardTitle(eyebrow: 'Recordatorios', title: 'Periodos para volver'),
              Text(
                'Al cobrar, el sistema sugiere cuándo recordarle al cliente que vuelva. '
                'Prioridad: lo que elija el cliente → el servicio → el negocio → la categoría.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
              const SizedBox(height: 16),
              FormSection(
                label: 'Opciones que se ofrecen al cobrar',
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final d in const [7, 10, 15, 21, 30, 45, 60, 90])
                    SelectTile(
                      dense: true,
                      label: '$d días',
                      selected: _options.contains(d),
                      onTap: () => setState(() {
                        _options = {..._options};
                        _options.contains(d) ? _options.remove(d) : _options.add(d);
                      }),
                    ),
                ]),
              ),
              FormSection(
                label: 'Periodo por defecto del negocio',
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  SelectTile(
                    dense: true,
                    label: 'Según la categoría${categoryDays == null ? '' : ' ($categoryDays d)'}',
                    selected: _override == null,
                    onTap: () => setState(() => _override = null),
                  ),
                  for (final d in const [10, 15, 21, 30, 45])
                    SelectTile(dense: true, label: '$d días', selected: _override == d, onTap: () => setState(() => _override = d)),
                ]),
              ),
            ]),
          ).reveal(2),
        ),
        AureaCard(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Eyebrow('Apariencia'),
                Text('Tema ${dark ? 'oscuro' : 'claro'}', style: context.at.d(22)),
                Text('Se recuerda en este dispositivo. Atajo: Alt T', style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
            ),
            Switch(value: dark, onChanged: (_) => ref.read(themeModeProvider.notifier).toggle()),
          ]),
        ).reveal(3),
        Align(
          alignment: Alignment.centerRight,
          child: AureaButton.gold(icon: AI.check, label: 'Guardar ajustes', loading: _saving, onPressed: _save),
        ).reveal(4),
      ]),
    );
  }
}
