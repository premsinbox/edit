import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_sheet.dart';
import '../../data/services/shape_renderer.dart';

Future<String?> openShapePicker() => showAppSheet<String>(
  'Shapes',
  Builder(
    builder:
        (context) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in shapeNames.entries)
              SizedBox(
                width: 94,
                height: 82,
                child: Tooltip(
                  message: entry.value,
                  child: OutlinedButton(
                    key: ValueKey('shape-${entry.key}'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Get.back(result: entry.key),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: CustomPaint(
                            painter: ShapePreview(
                              entry.key,
                              Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entry.key == 'rounded' ? 'Rounded' : entry.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
  ),
);
