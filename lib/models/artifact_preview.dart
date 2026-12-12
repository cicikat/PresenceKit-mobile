enum PreviewKind { image, html, markdown, text, pdf, model, download }

PreviewKind previewKind(Object? descriptor, String filename, String mime) {
  if (descriptor != null) {
    if (descriptor is Map && descriptor['version'] == 1) {
      for (final k in PreviewKind.values) {
        if (k.name == descriptor['kind']) return k;
      }
    }
    return PreviewKind.download;
  }
  final m = mime.split(';').first.trim().toLowerCase();
  final s =
      RegExp(r'\.([a-z0-9]+)$').firstMatch(filename.toLowerCase())?.group(1) ??
      '';
  if (const {'image/png', 'image/jpeg', 'image/webp'}.contains(m)) {
    return PreviewKind.image;
  }
  if (m == 'text/html' ||
      m == 'application/xhtml+xml' ||
      (m == 'text/plain' && {'html', 'htm'}.contains(s))) {
    return PreviewKind.html;
  }
  if ({
        'text/markdown',
        'application/markdown',
        'text/x-markdown',
      }.contains(m) ||
      (m == 'text/plain' && {'md', 'markdown'}.contains(s))) {
    return PreviewKind.markdown;
  }
  if (m == 'application/pdf') return PreviewKind.pdf;
  if ({'model/gltf-binary', 'model/gltf+json'}.contains(m)) {
    return PreviewKind.model;
  }
  if (m.startsWith('text/') ||
      {
        'application/json',
        'application/xml',
        'application/yaml',
        'application/javascript',
      }.contains(m)) {
    return PreviewKind.text;
  }
  if (m != 'application/octet-stream' && m.isNotEmpty) {
    return PreviewKind.download;
  }
  return switch (s) {
    'png' || 'jpg' || 'jpeg' || 'webp' => PreviewKind.image,
    'html' || 'htm' => PreviewKind.html,
    'md' || 'markdown' => PreviewKind.markdown,
    'pdf' => PreviewKind.pdf,
    'glb' || 'gltf' => PreviewKind.model,
    _
        when RegExp(
          r'^(txt|csv|tsv|log|py|js|mjs|ts|tsx|jsx|json|jsonl|yaml|yml|toml|ini|css|xml|sql|sh|ps1|rst|cfg|conf|c|h|cpp|hpp|rs|go|java|rb|php|r|lua)$',
        ).hasMatch(s) =>
      PreviewKind.text,
    _ => PreviewKind.download,
  };
}

bool textPreview(PreviewKind k) => const {
  PreviewKind.html,
  PreviewKind.markdown,
  PreviewKind.text,
}.contains(k);
