import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

class AppIcon extends StatelessWidget {
  const AppIcon(this.name, {super.key, this.size = 22, this.color});
  final String name;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => HugeIcon(
    icon: switch (name) {
      'add' => HugeIcons.strokeRoundedAdd01,
      'check' => HugeIcons.strokeRoundedTick02,
      'back' => HugeIcons.strokeRoundedArrowLeft01,
      'next' => HugeIcons.strokeRoundedArrowRight01,
      'search' => HugeIcons.strokeRoundedSearch01,
      'more' => HugeIcons.strokeRoundedMoreVertical,
      'image' => HugeIcons.strokeRoundedImage01,
      'text' => HugeIcons.strokeRoundedText,
      'qr' => HugeIcons.strokeRoundedQrCode,
      'pen' => HugeIcons.strokeRoundedPenTool01,
      'shape' => HugeIcons.strokeRoundedSquare,
      'undo' => HugeIcons.strokeRoundedUndo,
      'redo' => HugeIcons.strokeRoundedRedo,
      'lock' => HugeIcons.strokeRoundedSquareLock01,
      'unlock' => HugeIcons.strokeRoundedSquareUnlock01,
      'delete' => HugeIcons.strokeRoundedDelete02,
      'copy' => HugeIcons.strokeRoundedCopy01,
      'download' => HugeIcons.strokeRoundedDownload01,
      'share' => HugeIcons.strokeRoundedShare01,
      'close' => HugeIcons.strokeRoundedCancel01,
      'font' => HugeIcons.strokeRoundedTextFont,
      'color' => HugeIcons.strokeRoundedPaintBoard,
      'crop' => HugeIcons.strokeRoundedCrop,
      'fit' => HugeIcons.strokeRoundedMaximize01,
      'save' => HugeIcons.strokeRoundedBookmark01,
      'camera' => HugeIcons.strokeRoundedCamera01,
      'file' => HugeIcons.strokeRoundedFile01,
      _ => HugeIcons.strokeRoundedSettings01,
    },
    size: size,
    color:
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface,
  );
}

class Tool extends StatelessWidget {
  const Tool(this.icon, this.label, this.onTap, {super.key});
  final String icon, label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, color: onTap == null ? Colors.grey : null),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    ),
  );
}
