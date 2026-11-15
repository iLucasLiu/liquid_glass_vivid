# Glass buttons

`LiquidGlassButton` is available in the development version (`0.1.0-dev.2`). It supports circular icon buttons and naturally sized capsule controls, including category tabs. Selection and navigation belong to the caller. Arbitrary path outlines are not supported.

## Complete setup

Put the following in a bounded region such as `Scaffold.body`. The scope owns one background source; the buttons remain outside that source, so they do not recursively capture themselves.

```dart
LiquidGlassBackdropScope(
  forceTexture: true,
  child: Stack(
    fit: StackFit.expand,
    children: [
      LiquidGlassBackdrop(child: body),
      Positioned(
        top: 16,
        left: 16,
        child: LiquidGlassButton(
          tooltip: 'Back',
          onPressed: onBack,
          child: const Icon(Icons.arrow_back),
        ),
      ),
    ],
  ),
)
```

`forceTexture: true` makes the background source explicit on every renderer. Put an existing frosted header inside the same source if it should be visible through the buttons, and keep its title and actions outside. Use one scope per independently captured page. The shader/source fallback and accessibility behavior remain available.

The runnable [button demo](../example/lib/button_demo.dart) includes back, favorite, disabled and scrollable category buttons. Run the example and choose **按钮示例**.

## Sizing and interaction

- `minimumSize` defaults to 48×48. `padding` sizes the foreground; `surfaceInset` separates the visible glass from its larger hit target.
- `tint` controls the background material. `selectedColor` optionally adds a selected fill; the caller chooses foreground colors from its own theme.
- Set `onPressed: null` to disable activation; choose the desired disabled foreground styling in `child`.
- Pointer, keyboard, focus and tooltip use standard Flutter interaction. Reduced motion disables the press transition. A press scales the visual surface while keeping the hit target stable.
- Compact category rows can set `showShadow: false`. Leave vertical paint space around the row for the press scale, and retain horizontal clipping; the demo shows this setup.

## Performance

Ordinary buttons create only the shell shader. Press frames reuse the surface and foreground widgets. Compatible nearby surfaces in one scope share background capture and blur without increasing the sampled area or reducing their original resolution. Different tint/scale, distant controls, hidden pages and disposed controls retain their own lifecycle rules.

Choose `quality: LiquidGlassCaptureQuality.balanced` on the scope when lower-cost background sampling is preferred. See [performance measurement](performance.md) and [validation coverage](validation.md) for measured results and platform limits.
