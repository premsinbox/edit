import 'package:flutter/material.dart';
import 'app_icon.dart';

class CanvasSelectionStyle {
  static const accent = Color(0xff00a884); // WhatsApp green accent
}

/// Shared visual for element transforms and the master-image crop workspace.
/// Gesture ownership and hit-target dimensions stay with the owning editor.
class CanvasHandleKnob extends StatelessWidget {
  const CanvasHandleKnob({
    super.key,
    this.rotation = false,
    this.disabled = false,
  });
  final bool rotation, disabled;
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: rotation ? 32 : 13,
      height: rotation ? 32 : 13,
      decoration: BoxDecoration(
        color: disabled ? Colors.grey.shade200 : CanvasSelectionStyle.accent,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x4000a884), blurRadius: 7, spreadRadius: 3),
          BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child:
          rotation
              ? const AppIcon('redo', size: 16, color: Colors.white)
              : null,
    ),
  );
}
