import '../../models/studio_models.dart';
import 'backend_transport.dart';

/// User-side Muse spaces endpoints: `GET /spaces`, `GET /spaces/{id}`,
/// `GET /studio/library`, and `GET /studio/self-item`. Read-only from the
/// user's side: spaces belong to the character, who creates them — the user
/// only views and organises what already exists, so there is no
/// space-creation call here. Undeployed endpoints (404/405/501) degrade to
/// null so the UI shows an honest empty state.
mixin BackendStudioApi on BackendTransportCore {
  Future<List<StudioSpace>?> fetchStudioSpaces({
    required String token,
    String? charId,
  }) async {
    try {
      final query = BackendTransportCore.charQueryInternal(charId);
      final result = await requestInternal('/spaces$query', token: token);
      final raw = result['spaces'] ?? result['items'];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((item) => StudioSpace.fromJson(Map<String, dynamic>.from(item)))
          .whereType<StudioSpace>()
          .toList(growable: false);
    } on BackendException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405 || e.statusCode == 501) {
        return null;
      }
      rethrow;
    }
  }

  Future<List<StudioItem>?> fetchStudioItems({
    required String token,
    String? spaceId,
    String? charId,
  }) async {
    if (spaceId != null) {
      return (await fetchStudioSpace(
        token: token,
        spaceId: spaceId,
        charId: charId,
      ))?.items;
    }
    try {
      final query = BackendTransportCore.charQueryInternal(charId);
      final result = await requestInternal(
        '/studio/library$query',
        token: token,
      );
      return StudioItem.fromLibraryJson(result);
    } on BackendException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405 || e.statusCode == 501) {
        return null;
      }
      rethrow;
    }
  }

  Future<StudioSpace?> fetchStudioSpace({
    required String token,
    required String spaceId,
    String? charId,
  }) async {
    try {
      final query = BackendTransportCore.charQueryInternal(charId);
      final result = await requestInternal(
        '/spaces/${Uri.encodeComponent(spaceId)}$query',
        token: token,
      );
      if (result.containsKey('id')) {
        final space = StudioSpace.fromJson(result);
        return space?.id == spaceId ? space : null;
      }
      return StudioSpace.fromJson({'id': spaceId, 'items': result['items']});
    } on BackendException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405 || e.statusCode == 501) {
        return null;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> fetchStudioFilePage({
    required String token,
    required String spaceId,
    required String itemId,
    String? charId,
    int offset = 0,
  }) async {
    final q = Uri(
      queryParameters: {
        if (charId != null && charId.trim().isNotEmpty) 'char_id': charId,
        'offset': offset.toString(),
      },
    ).query;
    return requestInternal(
      '/spaces/${Uri.encodeComponent(spaceId)}/items/${Uri.encodeComponent(itemId)}/file?$q',
      token: token,
    );
  }

  Future<StudioSelfItemContent> fetchStudioSelfItem({
    required String token,
    required String path,
    String? charId,
  }) =>
      fetchStudioSelfPage(token: token, path: path, charId: charId, offset: 0);

  Future<StudioSelfItemContent> fetchStudioSelfPage({
    required String token,
    required String path,
    String? charId,
    required int offset,
  }) async {
    final query = Uri(
      queryParameters: {
        'path': path,
        if (offset > 0) 'offset': offset.toString(),
        if (charId != null && charId.trim().isNotEmpty)
          'char_id': charId.trim(),
      },
    ).query;
    final result = await requestInternal(
      '/studio/self-item?$query',
      token: token,
    );
    return StudioSelfItemContent.fromJson(result);
  }
}
