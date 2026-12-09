import 'dart:async';

import 'package:flutter/material.dart';

/// Wordmark assets in `logo/`. Both canvases are 1920×1080 and transparent.
///
/// [JubuLogo.animated] plays the GIF once through Flutter's image widget,
/// then swaps to the still PNG. Frames are never disposed by this widget.
/// The GIF crop is taller so the ladle can reach the top of the canvas.
class JubuLogo extends StatefulWidget {
  const JubuLogo({
    super.key,
    this.height = 72,
    this.animated = false,
  });

  /// Static PNG (`jubu-start.png`).
  const JubuLogo.still({
    super.key,
    this.height = 48,
  }) : animated = false;

  /// GIF once (`jubu-gif.gif`), then the still PNG.
  const JubuLogo.animated({
    super.key,
    this.height = 160,
  }) : animated = true;

  /// Target height of the cropped frame, before the parent width shrinks it.
  final double height;
  final bool animated;

  static const String stillAsset = 'logo/jubu-start.png';
  static const String gifAsset = 'logo/jubu-gif.gif';

  /// 65 frames at 50ms. Switch before the file loops.
  static const Duration gifDuration = Duration(milliseconds: 3250);

  static const double _srcW = 1920;
  static const double _srcH = 1080;

  /// Resting mark, with a little air so the ladle tip is not shaved.
  static const double _stillLeft = 256;
  static const double _stillTop = 280;
  static const double _stillW = 1440;
  static const double _stillH = 524;

  /// Full ladle swing. The handle reaches the top edge on some frames.
  static const double _gifLeft = 220;
  static const double _gifTop = 0;
  static const double _gifW = 1472;
  static const double _gifH = 804;

  @override
  State<JubuLogo> createState() => _JubuLogoState();
}

class _JubuLogoState extends State<JubuLogo> {
  Timer? _timer;
  bool _showStill = true;

  @override
  void initState() {
    super.initState();
    _showStill = !widget.animated;
    _armTimer();
  }

  @override
  void didUpdateWidget(JubuLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animated == widget.animated) return;
    _timer?.cancel();
    _showStill = !widget.animated;
    _armTimer();
  }

  void _armTimer() {
    if (!widget.animated || _showStill) return;
    _timer = Timer(JubuLogo.gifDuration, () {
      if (!mounted) return;
      setState(() => _showStill = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool still = _showStill || !widget.animated;
    return AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      alignment: Alignment.bottomCenter,
      child: _cropped(
        markLeft: still ? JubuLogo._stillLeft : JubuLogo._gifLeft,
        markTop: still ? JubuLogo._stillTop : JubuLogo._gifTop,
        markW: still ? JubuLogo._stillW : JubuLogo._gifW,
        markH: still ? JubuLogo._stillH : JubuLogo._gifH,
        child: Image.asset(
          still ? JubuLogo.stillAsset : JubuLogo.gifAsset,
          fit: BoxFit.fill,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }

  Widget _cropped({
    required double markLeft,
    required double markTop,
    required double markW,
    required double markH,
    required Widget child,
  }) {
    final double aspect = markW / markH;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : widget.height * aspect;
        double slotH = widget.height;
        double slotW = slotH * aspect;
        if (slotW > maxW && maxW > 0) {
          slotW = maxW;
          slotH = slotW / aspect;
        }
        final double imageW = slotW * JubuLogo._srcW / markW;
        final double imageH = slotH * JubuLogo._srcH / markH;
        return ClipRect(
          child: SizedBox(
            width: slotW,
            height: slotH,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: <Widget>[
                Positioned(
                  left: -markLeft * imageW / JubuLogo._srcW,
                  top: -markTop * imageH / JubuLogo._srcH,
                  width: imageW,
                  height: imageH,
                  child: child,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
