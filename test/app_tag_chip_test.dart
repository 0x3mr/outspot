import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/theme/app_theme.dart';
import 'package:outspot/core/widgets/app_tag_chip.dart';

void main() {
  testWidgets('selected tag chip paints its gradient behind the white label', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: AppTagChip(
                label: 'Outdoor',
                selected: true,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final middle = boundary.size.height ~/ 2;
    final pixel = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      // Inside the chip, left of the label.
      final offset = (middle * image.width + 10) * 4;
      return [for (var i = 0; i < 3; i++) bytes.getUint8(offset + i)];
    });

    // Gradient purple, not the light canvas colour that hid the label.
    final [red, green, _] = pixel!;
    expect(red, lessThan(200));
    expect(green, lessThan(150));
  });
}
