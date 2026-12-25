{{flutter_js}}
{{flutter_build_config}}
// One CanvasKit for every browser. A letter missing from the app's fonts is not
// looked for on Google's servers: there is nothing at 'fonts/'.
_flutter.loader.load({
  config: { canvasKitVariant: 'full', fontFallbackBaseUrl: 'fonts/' },
});
