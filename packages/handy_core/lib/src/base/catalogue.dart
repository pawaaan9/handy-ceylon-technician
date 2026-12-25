import 'json.dart';

/// Handy Ceylon's service categories and the services in them. Names are the English ones: show them through `t`.
class Catalogue {
  Catalogue(Json data) : categories = data.list('categories'), services = data.list('services');

  final List<Json> categories, services;

  Json? category(String? id) => categories.where((c) => c['id'] == id).firstOrNull;
  Json? service(String? id) => services.where((s) => s['id'] == id).firstOrNull;
  List<Json> servicesOf(String? categoryId) => [for (final s in services) if (s['categoryId'] == categoryId) s];

  /// Categories and services whose name, description or search words hold every word typed, in English or as [say] translates them.
  ({List<Json> categories, List<Json> services}) search(String typed, String Function(String) say) {
    final words = typed.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    bool has(Iterable<String> texts) {
      final all = [for (final t in texts) ...[t, say(t)]].join(' ').toLowerCase();
      return words.every(all.contains);
    }

    return (
      categories: [for (final c in categories) if (has([c.str('name'), c.str('description'), ...c.strings('keywords')])) c],
      services: [for (final s in services) if (has([s.str('name'), s.str('description'), category(s.str('categoryId'))?.str('name') ?? ''])) s],
    );
  }
}
