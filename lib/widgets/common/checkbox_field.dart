import 'package:flutter/material.dart';

class CheckboxField extends StatelessWidget {
  final bool value;
  final String? label;
  final Widget? labelWidget;
  final ValueChanged<bool> onChanged;

  const CheckboxField({
    super.key,
    required this.value,
    this.label,
    this.labelWidget,
    required this.onChanged,
  }) : assert(label != null || labelWidget != null);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child:
                  labelWidget ??
                  Text(label!, style: const TextStyle(fontSize: 14)),
            ),
          ),
        ],
      ),
    );
  }
}
