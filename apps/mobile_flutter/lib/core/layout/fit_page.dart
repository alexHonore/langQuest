import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A single phone-sized activity. Use the actual safe space left by the
/// header, keyboard and fixed controls. A small excess can be fitted, while
/// enlarged type and genuinely long content remain reachable at full size.
class FitPage extends StatelessWidget {
  const FitPage({super.key, required this.child, this.padding = EdgeInsets.zero, this.alignment = Alignment.center, this.minimumScale = .88});
  final Widget child;
  final EdgeInsets padding;
  final Alignment alignment;
  final double minimumScale;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1) > 1.1 ? 1.0 : minimumScale;
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: _ActivityBox(
              minimumScale: scale,
              alignment: alignment,
              child: SizedBox(width: box.maxWidth, child: child),
            ),
          ),
        );
      },
    ),
  );
}

class _ActivityBox extends FittedBox {
  const _ActivityBox({required this.minimumScale, required super.child, required super.alignment}) : super(fit: BoxFit.scaleDown);
  final double minimumScale;
  @override
  RenderFittedBox createRenderObject(BuildContext context) => _FitActivity(minimumScale, alignment, Directionality.of(context));
  @override
  void updateRenderObject(BuildContext context, covariant _FitActivity renderObject) {
    super.updateRenderObject(context, renderObject);
    if (renderObject.minimumScale != minimumScale) {
      renderObject.minimumScale = minimumScale;
      renderObject.markNeedsLayout();
    }
  }
}

class _FitActivity extends RenderFittedBox {
  _FitActivity(this.minimumScale, AlignmentGeometry alignment, TextDirection direction)
    : super(fit: BoxFit.scaleDown, alignment: alignment, textDirection: direction);
  double minimumScale;

  // The viewport supplies minHeight. A long page may exceed it only when
  // fitting the content would make the words and touch targets too small.
  Size _fit(Size natural, BoxConstraints box) => box.constrain(Size(natural.width, natural.height * minimumScale));
  @override
  Size computeDryLayout(BoxConstraints constraints) => _fit(super.computeDryLayout(constraints), constraints);
  @override
  void performLayout() {
    super.performLayout();
    size = _fit(size, constraints);
  }
}
