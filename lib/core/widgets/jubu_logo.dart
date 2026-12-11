import 'dart:async';

import 'package:flutter/material.dart';

/// Wordmark assets in `logo/`. Both canvases are 1920×1080 and transparent.
///
/// [JubuLogo.animated] plays the GIF once at the file's own frame timing.
/// The last frame stays up briefly, then the still PNG replaces it.
/// The GIF crop is taller so the ladle can reach the top of the canvas.
///
/// Do not set [Image.cacheWidth] on the GIF. A resized decode cannot keep
/// up with the 50ms frames, so the ladle looks slow.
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

  /// GIF once (`jubu-gif.gif`), hold the last frame, then the still PNG.
  const JubuLogo.animated({
    super.key,
    this.height = 160,
  }) : animated = true;

  /// Target height of the cropped frame, before the parent width shrinks it.
  final double height;
  final bool animated;

  static const String stillAsset = 'logo/jubu-start.png';
  static const String gifAsset = 'logo/jubu-gif.gif';

  /// Last frame index of the one-shot GIF (65 frames).
  static const int gifLastFrame = 64;

  /// How long the finished GIF frame stays before the still logo.
  static const Duration stillDelay = Duration(milliseconds: 1000);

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
  bool _endScheduled = false;

  @override
  void initState() {
    super.initState();
    _showStill = !widget.animated;
  }

  @override
  void didUpdateWidget(JubuLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animated == widget.animated) return;
    _timer?.cancel();
    _endScheduled = false;
    _showStill = !widget.animated;
  }

  /// Starts the hold only after the last GIF frame is actually on screen.
  void _onGifFrame(int? frame) {
    if (frame == null || frame < JubuLogo.gifLastFrame || _endScheduled) {
      return;
    }
    _endScheduled = true;
    _timer = Timer(JubuLogo.stillDelay, () {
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
    return IgnorePointer(
      child: AnimatedSize(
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
            frameBuilder: still
                ? null
                : (
                    BuildContext context,
                    Widget child,
                    int? frame,
                    bool wasSynchronouslyLoaded,
                  ) {
                    _onGifFrame(frame);
                    return child;
                  },
          ),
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
