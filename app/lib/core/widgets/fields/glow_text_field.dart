import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/aurea_tokens.dart';
import '../../theme/motion.dart';
import '../../ui/aurea_icons.dart';

/// Campo `.label` + `.input` del mockup:
/// etiqueta en mayúsculas arriba, borde line-strong, anillo dorado de 3 px al enfocar.
/// Efectos propios: sacudida al aparecer un error, mensaje que entra deslizando y check al validar.
/// Se integra con [Form]: `formKey.currentState!.validate()` dispara las animaciones.
class GlowTextField extends StatefulWidget {
  const GlowTextField({
    super.key,
    required this.label,
    this.controller,
    this.validator,
    this.icon,
    this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.autofillHints,
    this.obscureText = false,
    this.onSubmitted,
    this.onChanged,
    this.prefixText,
    this.autofocus = false,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
    this.focusNode,
  });

  final String label;
  final TextEditingController? controller;
  final String? Function(String value)? validator;
  final AI? icon;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final String? prefixText;
  final bool autofocus;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;
  final FocusNode? focusNode;

  @override
  State<GlowTextField> createState() => _GlowTextFieldState();
}

class _GlowTextFieldState extends State<GlowTextField> with SingleTickerProviderStateMixin {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late TextEditingController _controller;
  bool _ownsController = false;

  String? _error;
  bool _validatedOnce = false; // tras el primer intento, valida en vivo
  bool _obscured = true;

  bool get _focused => _focus.hasFocus;
  bool get _valid => _validatedOnce && _error == null && _controller.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    _shake.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  String? _runValidator(String? value) {
    final result = widget.validator?.call(value ?? '');
    if (result != _error || !_validatedOnce) {
      final appeared = result != null && _error == null;
      // El validador corre durante build/validate(): actualizar estado después del frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _error = result;
          _validatedOnce = true;
        });
        if (appeared) {
          HapticFeedback.lightImpact();
          _shake.forward(from: 0);
        }
      });
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final t = context.at;
    final hasError = _error != null;
    final accent = hasError ? c.bad : c.gold1;

    final input = AnimatedContainer(
      duration: Motion.fast,
      curve: Motion.gem,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(ARadius.input),
        border: Border.all(color: hasError ? c.bad : (_focused ? c.gold1 : c.lineStrong)),
        boxShadow: [
          // .input:focus { box-shadow: 0 0 0 3px rgb(201 160 80 / .22) }
          BoxShadow(color: accent.withValues(alpha: _focused || hasError ? .22 : 0), spreadRadius: 3),
        ],
      ),
      child: TextFormField(
        controller: _controller,
        focusNode: _focus,
        autofocus: widget.autofocus,
        keyboardType: widget.keyboardType,
        inputFormatters: widget.inputFormatters,
        textInputAction: widget.textInputAction,
        autofillHints: widget.autofillHints,
        obscureText: widget.obscureText && _obscured,
        onFieldSubmitted: widget.onSubmitted,
        onChanged: widget.onChanged,
        readOnly: widget.readOnly,
        onTap: widget.onTap,
        maxLines: widget.obscureText ? 1 : widget.maxLines,
        autovalidateMode: _validatedOnce ? AutovalidateMode.always : AutovalidateMode.disabled,
        validator: widget.validator == null ? null : _runValidator,
        style: TextStyle(fontSize: 14.4, color: c.ink, fontWeight: FontWeight.w500),
        cursorColor: c.gold1,
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hint,
          hintStyle: TextStyle(color: c.muted, fontWeight: FontWeight.w400),
          prefixText: widget.prefixText,
          prefixStyle: TextStyle(color: c.muted, fontSize: 14.4),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          // El error lo dibujamos nosotros (animado), ocultamos el nativo.
          errorStyle: const TextStyle(fontSize: 0, height: 0),
          contentPadding: EdgeInsets.symmetric(horizontal: widget.icon == null ? 12.8 : 0, vertical: 12),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          prefixIcon: widget.icon == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: AIcon(widget.icon!, size: 16, color: hasError ? c.bad : (_focused ? c.gold : c.muted)),
                ),
          suffixIcon: _buildSuffix(c),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // .label
        Padding(
          padding: const EdgeInsets.only(bottom: 4.8),
          child: AnimatedDefaultTextStyle(
            duration: Motion.fast,
            style: t.label.copyWith(color: hasError ? c.bad : (_focused ? c.gold : c.muted)),
            child: Text(widget.label.toUpperCase()),
          ),
        ),
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) {
            final v = _shake.value;
            final dx = math.sin(v * math.pi * 6) * 10 * (1 - v);
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
          child: input,
        ),
        AnimatedSize(
          duration: Motion.medium,
          curve: Motion.gem,
          alignment: Alignment.topLeft,
          child: AnimatedSwitcher(
            duration: Motion.medium,
            switchInCurve: Motion.gem,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -0.4), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: hasError
                ? Padding(
                    key: ValueKey(_error),
                    padding: const EdgeInsets.only(left: 4, top: 6),
                    child: Row(spacing: 6, children: [
                      AIcon(AI.alert, size: 14, color: c.bad),
                      Flexible(child: Text(_error!, style: TextStyle(fontSize: 12.5, color: c.bad))),
                    ]),
                  )
                : const SizedBox(key: ValueKey('no-error'), width: double.infinity),
          ),
        ),
      ],
    );
  }

  Widget? _buildSuffix(AureaColors c) {
    final check = AnimatedSwitcher(
      duration: Motion.medium,
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
        child: child,
      ),
      child: _valid
          ? Padding(
              key: const ValueKey('ok'),
              padding: const EdgeInsets.only(right: 10),
              child: Icon(Icons.check_circle_rounded, size: 18, color: c.ok),
            )
          : const SizedBox(key: ValueKey('none'), width: 0),
    );
    if (!widget.obscureText) return _valid ? check : null;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      check,
      IconButton(
        tooltip: _obscured ? 'Mostrar' : 'Ocultar',
        visualDensity: VisualDensity.compact,
        icon: AIcon(_obscured ? AI.eye : AI.lock, size: 16, color: c.muted),
        onPressed: () => setState(() => _obscured = !_obscured),
      ),
    ]);
  }
}
