import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../data/repos/clients_repo.dart';
import '../../data/session.dart';
import '../../shell/overlays.dart';

Future<void> openNewClient(BuildContext context, WidgetRef ref) => showAureaModal(
      context,
      eyebrow: 'Clientes',
      title: 'Nuevo cliente',
      builder: (_) => _NewClientForm(hostContext: context),
    );

class _NewClientForm extends ConsumerStatefulWidget {
  const _NewClientForm({required this.hostContext});
  final BuildContext hostContext;

  @override
  ConsumerState<_NewClientForm> createState() => _NewClientFormState();
}

class _NewClientFormState extends ConsumerState<_NewClientForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final id = await ClientsRepo(requireBiz(ref)).create(
        name: _name.text.trim(),
        phone: normalizeColombianMobile(_phone.text)!,
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showToast('Cliente creado.', tone: Tone.ok);
      if (widget.hostContext.mounted) widget.hostContext.go('/panel/clientes?id=$id');
    } catch (e) {
      showToast('$e', tone: Tone.bad);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModalBody(
      actions: [
        AureaButton(label: 'Cancelar', onPressed: () => Navigator.pop(context)),
        AureaButton.gold(label: 'Crear cliente', icon: AI.userplus, loading: _saving, onPressed: _save),
      ],
      child: Form(
        key: _form,
        child: Column(spacing: 16, children: [
          GlowTextField(
            label: 'Nombre completo',
            icon: AI.user,
            controller: _name,
            autofocus: true,
            validator: (v) => Validators.required(v, 'El nombre es obligatorio'),
          ),
          GlowTextField(
            label: 'Celular (WhatsApp)',
            icon: AI.phone,
            prefixText: '+57 ',
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: const [ColombianPhoneFormatter()],
            validator: Validators.phone,
          ),
          GlowTextField(label: 'Notas y preferencias', icon: AI.edit, controller: _notes, maxLines: 3, hint: 'Ej: degradado bajo, alérgico a la cera'),
        ]),
      ),
    );
  }
}
