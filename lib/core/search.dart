/// Whether any of [fields] contains [query], ignoring case and the spaces a
/// keyboard's autocomplete leaves around it. An empty query matches all.
bool matchesQuery(String query, Iterable<String> fields) {
  final q = query.trim().toLowerCase();
  return q.isEmpty || fields.any((f) => f.toLowerCase().contains(q));
}
