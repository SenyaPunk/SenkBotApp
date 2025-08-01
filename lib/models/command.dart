class Command {
  final String id;
  final String trigger;
  final String response;
  final String description;
  final String category;
  final DateTime createdAt;
  final bool isCustom;

  Command({
    required this.id,
    required this.trigger,
    required this.response,
    required this.description,
    required this.category,
    required this.createdAt,
    this.isCustom = false,
  });
}
