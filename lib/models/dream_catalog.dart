import 'model_helpers.dart';

class DreamCapabilities {
  const DreamCapabilities({
    this.supportedModes = const ['sandbox'],
    this.rpgAvailable = false,
    this.rpgContractVersion = '',
    this.rpgMaxPrimaryCharacters = 1,
  });

  final List<String> supportedModes;
  final bool rpgAvailable;
  final String rpgContractVersion;
  final int rpgMaxPrimaryCharacters;

  bool supportsMode(String mode) {
    if (mode == 'rpg') {
      return rpgAvailable && supportedModes.contains('rpg');
    }
    return supportedModes.contains(mode);
  }

  factory DreamCapabilities.fromJson(Map<String, dynamic> json) {
    final rawModes = json['supported_modes'];
    final modes = rawModes is List
        ? rawModes
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList(growable: false)
        : const ['sandbox'];
    final rpg = json['rpg'] is Map
        ? Map<String, dynamic>.from(json['rpg'] as Map)
        : const <String, dynamic>{};
    return DreamCapabilities(
      supportedModes: modes.isEmpty ? const ['sandbox'] : modes,
      rpgAvailable: rpg['available'] == true,
      rpgContractVersion: rpg['contract_version']?.toString() ?? '',
      rpgMaxPrimaryCharacters: modelActInt(rpg['max_primary_characters']) > 0
          ? modelActInt(rpg['max_primary_characters'])
          : 1,
    );
  }
}

class DreamScenarioOption {
  const DreamScenarioOption({
    required this.id,
    required this.title,
    this.progressable = true,
    this.source = '',
    this.graphVersion,
  });

  final String id;
  final String title;
  final bool progressable;
  final String source;
  final int? graphVersion;

  factory DreamScenarioOption.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim() ?? '';
    final title = json['title']?.toString().trim() ?? '';
    final gv = json['graph_version'];
    return DreamScenarioOption(
      id: id,
      title: title.isEmpty ? id : title,
      progressable: json['progressable'] != false,
      source: json['source']?.toString() ?? '',
      graphVersion: gv is int ? gv : int.tryParse(gv?.toString() ?? ''),
    );
  }
}
