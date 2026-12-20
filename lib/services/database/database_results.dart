part of 'database_helper.dart';

class DbSchemaCheckResult {
  final bool structureMatches;
  final List<String> differences;
  final int externalScadenzeCount;
  final int externalCardsCount;
  final int externalCategorieCount;

  const DbSchemaCheckResult({
    required this.structureMatches,
    required this.differences,
    required this.externalScadenzeCount,
    required this.externalCardsCount,
    required this.externalCategorieCount,
  });
}

class DbImportResult {
  final int scadenzeImported;
  final int cardsImported;
  final int categorieImported;

  const DbImportResult({
    required this.scadenzeImported,
    required this.cardsImported,
    required this.categorieImported,
  });
}

