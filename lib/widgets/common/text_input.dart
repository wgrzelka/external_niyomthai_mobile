import 'package:flutter/material.dart';

class TextInput extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final bool obscure;
  final IconData? prefixIcon;

  final TextInputType? keyboardType;
  final String? errorText;

  const TextInput({
    super.key,
    required this.label,
    required this.controller,
    this.obscure = false,
    this.prefixIcon,
    this.keyboardType,
    this.errorText,
  });

  @override
  State<TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<TextInput> {
  late bool _obscure;

  @override
  void initState() {
    super.initState();
    _obscure = widget.obscure;
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      keyboardType: widget.keyboardType,
      decoration: InputDecoration(
        labelText: widget.label,

        // ✅ KLUCZOWA ZMIANA — ZAWIJANY ERROR
        error: widget.errorText != null
            ? Text(
                widget.errorText!,
                softWrap: true,
                maxLines: 3,
                overflow: TextOverflow.visible,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              )
            : null,

        prefixIcon: widget.prefixIcon != null ? Icon(widget.prefixIcon) : null,

        suffixIcon: widget.obscure
            ? IconButton(
                icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                onPressed: () {
                  setState(() {
                    _obscure = !_obscure;
                  });
                },
              )
            : null,

        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
