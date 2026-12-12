import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ReceiptCropPage extends StatefulWidget {
  const ReceiptCropPage({super.key, required this.photo});

  final XFile photo;

  @override
  State<ReceiptCropPage> createState() => _ReceiptCropPageState();
}

class _ReceiptCropPageState extends State<ReceiptCropPage> {
  static const _handleSize = 48.0;
  static const _cornerNames = [
    'Top left corner',
    'Top right corner',
    'Bottom right corner',
    'Bottom left corner',
  ];

  static const _fullPhoto = [
    Offset.zero,
    Offset(1, 0),
    Offset(1, 1),
    Offset(0, 1),
  ];
  List<Offset> _corners = _fullPhoto;
  final _previewTransform = TransformationController();
  Key _viewerKey = UniqueKey();
  final _dragStarts = <int, ({Offset pointer, Offset corner})>{};
  ui.Image? _image;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadPhoto();
  }

  Future<void> _loadPhoto() async {
    try {
      final bytes = await widget.photo.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        if (mounted) {
          setState(() => _image = frame.image);
        } else {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not preview the crop. Tap OK to use the full photo.',
        );
      }
    }
  }

  @override
  void dispose() {
    _previewTransform.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _moveCorner(int index, Offset position) {
    final corners = [..._corners];
    corners[index] = Offset(
      position.dx.clamp(0, 1).toDouble(),
      position.dy.clamp(0, 1).toDouble(),
    );

    // Keep the outline convex and give each corner space to move.
    for (var i = 0; i < corners.length; i++) {
      final edge = corners[(i + 1) % 4] - corners[i];
      final nextEdge = corners[(i + 2) % 4] - corners[(i + 1) % 4];
      final turn = edge.dx * nextEdge.dy - edge.dy * nextEdge.dx;
      if (edge.distanceSquared < 0.0025 || turn < 0.0025) return;
    }
    setState(() => _corners = corners);
  }

  Future<void> _useCrop() async {
    if (_image == null || identical(_corners, _fullPhoto)) {
      Navigator.pop(context, widget.photo);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final bytes = await _renderCrop(_image!, _corners);
      if (mounted) {
        const filename = 'receipt-crop.png';
        Navigator.pop(
          context,
          XFile.fromData(
            bytes,
            path: filename,
            name: filename,
            mimeType: 'image/png',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error =
              'Could not crop the photo. Adjust the corners or reset the crop.';
        });
      }
    }
  }

  Widget _buildPreview(ui.Image image) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = Size(
          math.max(0, constraints.maxWidth - _handleSize),
          math.max(0, constraints.maxHeight - _handleSize),
        );
        final photoSize = applyBoxFit(
          BoxFit.contain,
          Size(image.width.toDouble(), image.height.toDouble()),
          available,
        ).destination;
        if (photoSize.isEmpty) return const SizedBox.shrink();

        final photoRect = Alignment.center.inscribe(
          photoSize,
          Offset.zero & constraints.biggest,
        );
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                key: _viewerKey,
                transformationController: _previewTransform,
                panEnabled: !_saving,
                scaleEnabled: !_saving,
                minScale: 1,
                maxScale: 5,
                child: Stack(
                  children: [
                    Positioned.fromRect(
                      rect: photoRect,
                      child: RawImage(image: image, fit: BoxFit.fill),
                    ),
                  ],
                ),
              ),
              AnimatedBuilder(
                animation: _previewTransform,
                builder: (context, _) => _buildCropOverlay(photoRect),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCropOverlay(Rect photoRect) {
    // Keep the handles the same size on screen as the photo zooms.
    final visiblePhoto = MatrixUtils.transformRect(
      _previewTransform.value,
      photoRect,
    );
    final positions = [
      for (final corner in _corners)
        visiblePhoto.topLeft +
            Offset(
              corner.dx * visiblePhoto.width,
              corner.dy * visiblePhoto.height,
            ),
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: CustomPaint(painter: _CropOutline(visiblePhoto, positions)),
        ),
        for (var index = 0; index < positions.length; index++)
          _buildHandle(index, positions[index], visiblePhoto.size),
      ],
    );
  }

  void _resetCrop() {
    _previewTransform.value = Matrix4.identity();
    setState(() {
      _viewerKey = UniqueKey();
      _corners = _fullPhoto;
      _error = null;
    });
  }

  Widget _buildHandle(int index, Offset center, Size photoSize) {
    return Positioned(
      left: center.dx - _handleSize / 2,
      top: center.dy - _handleSize / 2,
      width: _handleSize,
      height: _handleSize,
      child: Semantics(
        label: _cornerNames[index],
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: _saving
              ? null
              : (details) {
                  setState(() {
                    // Stop any remaining zoom or pan momentum during a corner drag.
                    _viewerKey = UniqueKey();
                    _dragStarts[index] = (
                      pointer: details.globalPosition,
                      corner: _corners[index],
                    );
                  });
                },
          onPanUpdate: _saving
              ? null
              : (details) {
                  final start = _dragStarts[index]!;
                  final movement = details.globalPosition - start.pointer;
                  _moveCorner(
                    index,
                    start.corner +
                        Offset(
                          movement.dx / photoSize.width,
                          movement.dy / photoSize.height,
                        ),
                  );
                },
          onPanEnd: (_) => _dragStarts.remove(index),
          onPanCancel: () => _dragStarts.remove(index),
          child: const Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xFF4FD1A1),
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(color: Color(0xFF16201C), width: 2),
                ),
              ),
              child: SizedBox.square(dimension: 20),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return PopScope<XFile>(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: const Color(0xFF16201C),
        appBar: AppBar(
          backgroundColor: const Color(0xFF16201C),
          foregroundColor: Colors.white,
          automaticallyImplyLeading: !_saving,
          title: const Text('Crop receipt'),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              children: [
                if (image != null)
                  const Text(
                    'Pinch to zoom. Drag the corners to fit the receipt.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white),
                  ),
                Expanded(
                  child: image != null
                      ? _buildPreview(image)
                      : Center(
                          child: _error == null
                              ? const CircularProgressIndicator()
                              : null,
                        ),
                ),
                if (_error case final message?)
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    TextButton(
                      onPressed: image == null || _saving ? null : _resetCrop,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white38,
                      ),
                      child: const Text('Reset crop'),
                    ),
                    FilledButton(
                      onPressed: _saving || (image == null && _error == null)
                          ? null
                          : _useCrop,
                      child: Text(_saving ? 'Cropping…' : 'OK'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CropOutline extends CustomPainter {
  const _CropOutline(this.photoRect, this.points);

  final Rect photoRect;
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()..addPolygon(points, true);
    final shade = Path.combine(
      PathOperation.difference,
      Path()..addRect(photoRect),
      outline,
    );
    canvas.drawPath(shade, Paint()..color = Colors.black54);
    canvas.drawPath(
      outline,
      Paint()
        ..color = const Color(0xFF4FD1A1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CropOutline oldDelegate) => true;
}

Future<Uint8List> _renderCrop(ui.Image image, List<Offset> corners) async {
  final points = [
    for (final corner in corners)
      Offset(corner.dx * image.width, corner.dy * image.height),
  ];
  final [topLeft, topRight, bottomRight, bottomLeft] = points;
  final width = math.max(
    (topRight - topLeft).distance,
    (bottomRight - bottomLeft).distance,
  );
  final height = math.max(
    (bottomLeft - topLeft).distance,
    (bottomRight - topRight).distance,
  );
  final scale = math.min(1.0, 2200 / math.max(width, height));
  var bytes = await _encodeCrop(image, points, width * scale, height * scale);
  if (bytes.length > 10 * 1024 * 1024) {
    bytes = await _encodeCrop(
      image,
      points,
      width * scale * 0.65,
      height * scale * 0.65,
    );
  }
  return bytes;
}

Future<Uint8List> _encodeCrop(
  ui.Image image,
  List<Offset> points,
  double width,
  double height,
) async {
  final [topLeft, topRight, bottomRight, bottomLeft] = points;
  final outputWidth = math.max(1, width.round());
  final outputHeight = math.max(1, height.round());
  final right = topRight - bottomRight;
  final bottom = bottomLeft - bottomRight;
  final skew = topLeft + bottomRight - topRight - bottomLeft;
  final determinant = right.dx * bottom.dy - bottom.dx * right.dy;
  final horizontal = (skew.dx * bottom.dy - bottom.dx * skew.dy) / determinant;
  final vertical = (right.dx * skew.dy - skew.dx * right.dy) / determinant;

  // Map the output rectangle to the four photo corners, then invert the
  // transform so the canvas draws the selected area into the output rectangle.
  final xAxis = topRight * (1 + horizontal) - topLeft;
  final yAxis = bottomLeft * (1 + vertical) - topLeft;
  final transform = Matrix4.identity()
    ..setEntry(0, 0, xAxis.dx / outputWidth)
    ..setEntry(1, 0, xAxis.dy / outputWidth)
    ..setEntry(0, 1, yAxis.dx / outputHeight)
    ..setEntry(1, 1, yAxis.dy / outputHeight)
    ..setEntry(0, 3, topLeft.dx)
    ..setEntry(1, 3, topLeft.dy)
    ..setEntry(3, 0, horizontal / outputWidth)
    ..setEntry(3, 1, vertical / outputHeight);
  transform.invert();

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(Colors.white, BlendMode.src)
    ..transform(transform.storage)
    ..clipPath(Path()..addPolygon(points, true), doAntiAlias: false);
  canvas.drawImage(
    image,
    Offset.zero,
    Paint()..filterQuality = FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  try {
    final output = await picture.toImage(outputWidth, outputHeight);
    try {
      final data = (await output.toByteData(format: ui.ImageByteFormat.png))!;
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      output.dispose();
    }
  } finally {
    picture.dispose();
  }
}
