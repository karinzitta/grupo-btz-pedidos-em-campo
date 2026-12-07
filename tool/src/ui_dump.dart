final class UiNode {
  const UiNode({
    required this.label,
    required this.package,
    required this.className,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.clickable,
  });

  /// The visible text, or the accessibility description when there is none:
  /// Flutter reports most of its labels through the latter.
  final String label;
  final String package;
  final String className;
  final int left;
  final int top;
  final int right;
  final int bottom;
  final bool clickable;

  int get centerX => (left + right) ~/ 2;
  int get centerY => (top + bottom) ~/ 2;

  bool get isTextField => className.endsWith('EditText');

  @override
  String toString() => '$className "$label" [$left,$top][$right,$bottom]';
}

final _nodeTag = RegExp('<node [^>]*>');
final _attribute = RegExp(r'([\w-]+)="([^"]*)"');
final _bounds = RegExp(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]');

List<UiNode> parseUiDump(String xml) {
  final nodes = <UiNode>[];
  for (final tag in _nodeTag.allMatches(xml)) {
    final attributes = {
      for (final match in _attribute.allMatches(tag[0]!))
        match[1]!: _unescape(match[2]!),
    };
    final bounds = _bounds.firstMatch(attributes['bounds'] ?? '');
    if (bounds == null) continue;
    final text = attributes['text'] ?? '';
    final description = attributes['content-desc'] ?? '';
    nodes.add(
      UiNode(
        label: text.isNotEmpty ? text : description,
        package: attributes['package'] ?? '',
        className: attributes['class'] ?? '',
        left: int.parse(bounds[1]!),
        top: int.parse(bounds[2]!),
        right: int.parse(bounds[3]!),
        bottom: int.parse(bounds[4]!),
        clickable: attributes['clickable'] == 'true',
      ),
    );
  }
  return nodes;
}

extension UiNodeSearch on List<UiNode> {
  /// The topmost node whose label contains [text], ignoring case. Among
  /// several, the one with the shortest label wins, so "Save" finds the button
  /// before a paragraph that mentions it.
  UiNode? find(String text) {
    final needle = text.toLowerCase();
    final matches =
        where((node) => node.label.toLowerCase().contains(needle)).toList()
          ..sort((a, b) {
            final byLength = a.label.length.compareTo(b.label.length);
            return byLength != 0 ? byLength : a.top.compareTo(b.top);
          });
    return matches.firstOrNull;
  }

  /// Every node whose label is exactly [text], from the top of the screen down.
  List<UiNode> findAllExact(String text) {
    final needle = text.toLowerCase();
    return where((node) => node.label.toLowerCase() == needle).toList()
      ..sort((a, b) => a.top.compareTo(b.top));
  }

  /// A node whose label contains every one of [parts], for telling apart
  /// cards that share a name.
  UiNode? findWith(List<String> parts) {
    final needles = [for (final part in parts) part.toLowerCase()];
    return where((node) {
      final label = node.label.toLowerCase();
      return needles.every(label.contains);
    }).firstOrNull;
  }

  UiNode? findExact(String text) {
    final needle = text.toLowerCase();
    return where((node) => node.label.toLowerCase() == needle).firstOrNull;
  }

  List<UiNode> get textFields =>
      where((node) => node.isTextField).toList()
        ..sort((a, b) => a.top.compareTo(b.top));
}

final _numericReference = RegExp(r'&#(x[0-9a-fA-F]+|\d+);');

String _unescape(String value) => value
    .replaceAllMapped(_numericReference, (match) {
      final code = match[1]!;
      return String.fromCharCode(
        code.startsWith('x')
            ? int.parse(code.substring(1), radix: 16)
            : int.parse(code),
      );
    })
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');
