import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/chat_artifact.dart';
import '../models/studio_models.dart';
import '../services/backend_client.dart';

/// Drives the Muse studio hub (Phase 4.1). The UI layer never touches
/// [BackendClient] directly; all network access goes through this
/// controller and `lib/services/api/studio_api.dart`.
/// Null lists mean "endpoint unavailable" and render as an honest
/// empty state — never fake spaces.
class StudioController extends ChangeNotifier {
  StudioController({
    required this.backend,
    required this.token,
    this.charId,
    this.sessionId,
    this.loadDiaryEntry,
  });

  final BackendClient Function() backend;
  final String Function() token;
  final String? Function()? charId;
  final Future<String?> Function()? sessionId;
  final Future<DiaryDetail> Function(String date)? loadDiaryEntry;

  List<StudioSpace>? spaces;
  List<StudioItem>? library;
  bool loading = false;
  String? error;
  String query = '';
  int _generation = 0;
  bool _disposed = false;

  List<StudioSpace> get visibleSpaces {
    final all = spaces ?? const <StudioSpace>[];
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where(
          (space) =>
              space.title.toLowerCase().contains(q) ||
              space.subtitle.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  Future<void> load() async {
    if (loading || _disposed) return;
    final generation = _generation;
    final currentChar = charId?.call();
    loading = true;
    error = null;
    notifyListeners();
    try {
      final access = token();
      final results = await Future.wait([
        backend().fetchStudioSpaces(token: access, charId: currentChar),
        backend().fetchStudioItems(token: access, charId: currentChar),
      ]);
      if (_disposed || generation != _generation) return;
      spaces = results[0] as List<StudioSpace>?;
      library = results[1] as List<StudioItem>?;
    } on BackendException catch (e) {
      if (_disposed || generation != _generation) return;
      error = e.message;
    } catch (e) {
      if (_disposed || generation != _generation) return;
      error = e.toString();
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  int get identityGeneration => _generation;

  Future<StudioSpace?> loadSpace(String spaceId) async {
    final generation = _generation;
    final owner = charId?.call();
    final access = token();
    final space = await backend().fetchStudioSpace(
      token: access,
      spaceId: spaceId,
      charId: owner,
    );
    if (_disposed ||
        generation != _generation ||
        owner != charId?.call() ||
        access != token()) {
      return null;
    }
    return space;
  }

  Future<StudioSelfItemContent> loadSelfItem(String path) async {
    final gen = _generation, owner = charId?.call(), access = token();
    var page = await backend().fetchStudioSelfItem(
      token: access,
      charId: owner,
      path: path,
    );
    final rev = page.revision, buf = StringBuffer();
    int offset = 0;
    for (int i = 0; ; i++) {
      if (gen != _generation ||
          _disposed ||
          owner != charId?.call() ||
          access != token() ||
          rev != page.revision) {
        throw const BackendException('文件或会话已改变');
      }
      buf.write(page.content);
      final next = page.nextOffset;
      if (!page.truncated ||
          next == null ||
          i >= 63 ||
          buf.length >= 1024 * 1024) {
        return StudioSelfItemContent(
          path: path,
          content: buf.toString(),
          truncated: page.truncated,
          revision: rev,
        );
      }
      if (next <= offset || next != offset + page.content.runes.length) {
        throw const BackendException('文件分页不一致');
      }
      offset = next;
      page = await backend().fetchStudioSelfPage(
        token: access,
        charId: owner,
        path: path,
        offset: offset,
      );
    }
  }

  ChatArtifact? resolveArtifact(StudioItem item) {
    final a = item.toArtifact();
    if (a == null ||
        item.kind != 'artifact_ref' ||
        (item.data['preview_v1'] != null && item.data['filename'] != null)) {
      return a;
    }
    // Old servers may supply a bare reference in a space. Use canonical scoped library metadata when available.
    for (final record in library ?? const <StudioItem>[]) {
      if (record.kind == 'artifact_ref' && record.ref == a.id) {
        return record.toArtifact() ?? a;
      }
    }
    return a;
  }

  Future<StudioSelfItemContent> loadSpaceFile(StudioItem item) async {
    final gen = _generation, owner = charId?.call(), access = token();
    final buf = StringBuffer();
    int offset = 0;
    int? revision;
    for (int page = 0; page < 64; page++) {
      final r = await backend().fetchStudioFilePage(
        token: access,
        charId: owner,
        spaceId: item.spaceId,
        itemId: item.id,
        offset: offset,
      );
      if (gen != _generation ||
          _disposed ||
          charId?.call() != owner ||
          token() != access) {
        throw const BackendException('会话已改变');
      }
      final ri = r['item'];
      if (ri is Map && ri['revision'] is int) {
        final rev = ri['revision'] as int;
        if (revision != null && revision != rev) {
          throw const BackendException('文件已更新，请重新打开');
        }
        revision = rev;
      }
      final chunk = r['content'];
      if (chunk is! String) throw const BackendException('文件正文不可用');
      buf.write(chunk);
      final end = r['truncated'] != true;
      if (end &&
          r['chars'] is int &&
          r['chars'] != offset + chunk.runes.length) {
        throw const BackendException('文件不完整');
      }
      if (end || buf.length >= 1024 * 1024 || page == 63) {
        return StudioSelfItemContent(
          path: item.ref,
          content: buf.toString(),
          truncated: !end,
        );
      }
      final next = r['next_offset'];
      final advance = chunk.runes.length;
      if (advance == 0 || (next != null && next != offset + advance)) {
        throw const BackendException('文件分页不一致');
      }
      offset += advance;
    }
    throw const BackendException('文件读取失败');
  }

  Future<Uint8List> fetchArtifactBytes(
    ChatArtifact artifact, {
    bool preview = false,
  }) async {
    if (artifact.size > artifact.fetchLimit) {
      throw const BackendException('文件超过手机读取上限');
    }
    final gen = _generation, owner = charId?.call(), access = token();
    void verify() {
      if (_disposed ||
          gen != _generation ||
          owner != charId?.call() ||
          access != token()) {
        throw const BackendException('会话已改变');
      }
    }

    final scoped = await sessionId?.call();
    verify();
    final bytes = await backend().downloadChatArtifact(
      preview ? artifact.previewPath : artifact.downloadPath,
      token: access,
      sessionId: scoped,
      maxBytes: artifact.fetchLimit,
    );
    verify();
    return bytes;
  }

  Future<DiaryDetail?> openDiary(String date) async {
    final loader = loadDiaryEntry;
    if (loader == null) return null;
    return loader(date);
  }

  void invalidateForIdentityChange() {
    _generation++;
    spaces = null;
    library = null;
    loading = false;
    error = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
