import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/widgets/recoverable_tiles.dart';

class _Tiles extends TileProvider {
  final images = <_Tile>[];

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final image = _Tile(images.isEmpty);
    images.add(image);
    return image;
  }
}

class _Tile extends ImageProvider<_Tile> {
  _Tile(this.fails);
  bool fails;
  int attempts = 0;

  @override
  Future<_Tile> obtainKey(ImageConfiguration configuration) async => this;

  @override
  void resolveStreamForKey(
    ImageConfiguration configuration,
    ImageStream stream,
    _Tile key,
    ImageErrorListener handleError,
  ) {
    attempts++;
    final image = fails
        ? Future<ImageInfo>.error(StateError('offline'))
        : Future.value(ImageInfo(image: _pixel()));
    stream.setCompleter(OneFrameImageStreamCompleter(image));
  }

  ui.Image _pixel() {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
    final picture = recorder.endRecording();
    final pixel = picture.toImageSync(1, 1);
    picture.dispose();
    return pixel;
  }
}

void main() {
  testWidgets(
    'retry and successful refresh only reload failed tiles at the same zoom',
    (tester) async {
      final tiles = _Tiles();
      Widget map(int refresh) => MaterialApp(
        home: Scaffold(
          body: FlutterMap(
            children: [RecoverableTiles(refresh: refresh, tileProvider: tiles)],
          ),
        ),
      );
      await tester.pumpWidget(map(0));
      await tester.pumpAndSettle();
      final retry = find.byTooltip('Retry map tiles');
      expect(retry, findsOneWidget);
      final failed = tiles.images.first;
      expect(tiles.images.length, greaterThan(1));
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(failed.attempts, 2);
      expect(retry, findsOneWidget);
      failed.fails = false;
      await tester.pumpWidget(map(1));
      await tester.pumpAndSettle();
      expect(failed.attempts, 3);
      expect(retry, findsNothing);
      await tester.pumpWidget(map(2));
      await tester.pumpAndSettle();
      expect(failed.attempts, 3);
      expect(tiles.images.skip(1).map((t) => t.attempts), everyElement(1));
    },
  );
}
