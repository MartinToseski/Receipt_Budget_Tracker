import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/services/auth_service.dart';
import '../challenge_store.dart';

const _genericError = 'Something went wrong. Please try again.';

class ChallengeApiException implements Exception {
  ChallengeApiException(this.message, [this.fieldErrors = const {}]);

  final String message;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

class ChallengeService {
  ChallengeService({
    http.Client? client,
    AuthService? authService,
  })  : _client = client,
        _authService = authService ?? const AuthService();

  final http.Client? _client;
  final AuthService _authService;

  static const _timeout = Duration(seconds: 10);

  Future<List<Challenge>> listChallenges({String? status, String? currentUsername}) async {
    final data = await _send(
      'GET',
      'challenges/',
      query: {if (status != null && status.isNotEmpty) 'status': status},
    );
    final rawList = data is List
        ? data
        : (data is Map && data['results'] is List ? data['results'] as List : <dynamic>[]);
    final fetched = rawList
        .map((item) => Challenge.fromJson(Map<String, dynamic>.from(item as Map), currentUsername: currentUsername))
        .toList();
    ChallengeStore.challenges
      ..clear()
      ..addAll(fetched);
    return fetched;
  }

  Future<Challenge?> getChallenge(String id, {String? currentUsername}) async {
    final data = await _send('GET', 'challenges/$id/');
    if (data is Map) {
      ChallengeStore.upsertFromJson(Map<String, dynamic>.from(data), currentUsername: currentUsername);
      return ChallengeStore.getById(id);
    }
    return null;
  }

  Future<Challenge> createChallenge(Map<String, dynamic> payload, {String? currentUsername}) async {
    final data = await _send('POST', 'challenges/', body: payload) as Map;
    final created = Challenge.fromJson(Map<String, dynamic>.from(data), currentUsername: currentUsername)
      ..isOrganiser = true;
    ChallengeStore.addChallenge(created);
    return created;
  }

  Future<Challenge> updateChallenge(String id, Map<String, dynamic> payload, {String? currentUsername}) async {
    final data = await _send('PATCH', 'challenges/$id/', body: payload) as Map;
    ChallengeStore.upsertFromJson(Map<String, dynamic>.from(data), currentUsername: currentUsername);
    return ChallengeStore.getById(id)!;
  }

  Future<void> deleteChallenge(String id) async {
    await _send('DELETE', 'challenges/$id/');
    ChallengeStore.deleteChallenge(id);
  }

  Future<void> joinChallenge(
    String id, {
    List<int> trackedCategoryIds = const [],
    List<String> trackedCategoryNames = const [],
  }) async {
    await _send(
      'POST',
      'challenges/$id/join/',
      body: {
        'tracked_category_ids': trackedCategoryIds,
        'tracked_category_names': trackedCategoryNames,
      },
    );
    ChallengeStore.joinChallenge(id, trackedCategoryNames: trackedCategoryNames);
  }

  Future<void> withdrawChallenge(String id) async {
    await _send('DELETE', 'challenges/$id/withdraw/');
    ChallengeStore.withdrawChallenge(id);
  }

  Future<List<Participant>> getLeaderboard(String id, {String? currentUsername}) async {
    final data = await _send('GET', 'challenges/$id/leaderboard/') as Map;
    final rows = data['leaderboard'] is List ? data['leaderboard'] as List : <dynamic>[];
    final entries = rows
        .map((e) => Participant.fromJson(Map<String, dynamic>.from(e as Map), currentUsername: currentUsername))
        .toList();
    final challenge = ChallengeStore.getById(id);
    if (challenge != null) {
      challenge.participants = entries;
    }
    return entries;
  }

  Future<List<Participant>> getParticipants(String challengeId, {String? currentUsername}) async {
      final data = await _send('GET', 'challenges/$challengeId/participants/') as Map;
      final rows = data['participants'] is List ? data['participants'] as List : <dynamic>[];
      final entries = rows
          .map((e) => Participant.fromJson(Map<String, dynamic>.from(e as Map), currentUsername: currentUsername))
          .toList();
      final challenge = ChallengeStore.getById(challengeId);
      if (challenge != null) {
        challenge.participants = entries;
      }
      return entries;
    }

    Future<void> removeParticipant(String challengeId, String userId) async {
      await _send('DELETE', 'challenges/$challengeId/participants/$userId/');
      final challenge = ChallengeStore.getById(challengeId);
      if (challenge != null) {
        final beforeLen = challenge.participants.length;
        challenge.participants.removeWhere((p) => p.id == userId || p.username == userId);
        if (beforeLen > 0) {
          challenge.participantsCount = challenge.participants.length;
        } else if (challenge.participantsCount > 0) {
          challenge.participantsCount -= 1;
        }
      }
    }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final token = await _authService.getToken();
    if (token == null || token.isEmpty) {
      throw ChallengeApiException('Your session has expired. Please log in again.');
    }

    final uri = Uri.parse('${AuthService.baseUrl}/api/$path')
        .replace(queryParameters: query == null || query.isEmpty ? null : query);
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Token $token',
      });
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      final client = _client ?? http.Client();
      try {
        response = await http.Response.fromStream(await client.send(request).timeout(_timeout));
      } finally {
        if (_client == null) client.close();
      }
    } on TimeoutException {
      throw ChallengeApiException('The server did not answer. Check your connection and try again.');
    } on http.ClientException {
      throw ChallengeApiException('Can’t reach the server. Check your connection and try again.');
    }

    return _decode(response);
  }

  dynamic _decode(http.Response response) {
    final status = response.statusCode;
    dynamic data;
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(response.body);
      } on FormatException {
        throw ChallengeApiException(_genericError);
      }
    }

    if (status >= 200 && status < 300) return data;
    if (status == 401) throw ChallengeApiException('Your session has expired. Please log in again.');
    if (status == 403) throw ChallengeApiException('You are not authorized to perform this action.');
    if (status == 404) throw ChallengeApiException('This item no longer exists. Refresh and try again.');

    final fieldErrors = <String, String>{};
    if (data is Map) {
      for (final entry in data.entries) {
        final value = entry.value;
        fieldErrors['${entry.key}'] = value is List ? value.join(' ') : '$value';
      }
    }
    final message = fieldErrors['detail'] ?? (fieldErrors.isEmpty ? _genericError : fieldErrors.values.join('\n'));
    throw ChallengeApiException(message, fieldErrors);
  }
}