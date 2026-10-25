import '../../providers/world_book_provider.dart';

/// Active worldbook entries named `[InitVar]`, in book/entry order.
Future<List<String>> collectTavernInitVarSources(
  WorldBookProvider provider,
  String? assistantId,
) async {
  await provider.initialize();
  final activeIds = provider.activeBookIdsFor(assistantId).toSet();
  final sources = <String>[];
  for (final book in provider.books) {
    if (!book.enabled || !activeIds.contains(book.id)) continue;
    for (final entry in book.entries) {
      if (!entry.enabled) continue;
      if (entry.name.toLowerCase().contains('[initvar]')) {
        sources.add(entry.content);
      }
    }
  }
  return sources;
}
