import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/providers/settings_provider.dart';
import 'package:Kelivo/core/services/api/chat_api_service.dart';
import 'package:Kelivo/core/services/api/stream/stream_chunk.dart';
import 'package:Kelivo/core/services/api/stream/stream_chunk_handler.dart';
import 'package:Kelivo/core/services/preset/tavern_request_enricher.dart';

ProviderConfig _openAIConfig(String baseUrl) {
  return ProviderConfig(
    id: 'TavernContinuationTest',
    enabled: true,
    name: 'TavernContinuationTest',
    apiKey: 'test-key',
    baseUrl: baseUrl,
    providerType: ProviderKind.openai,
  );
}

String _sse(Map<String, dynamic> payload) => 'data: ${jsonEncode(payload)}\n\n';

Future<TextGenerationResult> _collect(Stream<StreamChunk> stream) async {
  final handler = StreamChunkHandler();
  await for (final chunk in stream) {
    handler.handle(chunk);
  }
  return handler.toResult();
}

void main() {
  test('length finish triggers one continuation and merges the text', () async {
    final bodies = <Map<String, dynamic>>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      await server.close(force: true);
    });

    server.listen((request) async {
      final body = (jsonDecode(await utf8.decoder.bind(request).join()) as Map)
          .cast<String, dynamic>();
      bodies.add(body);
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType(
        'text',
        'event-stream',
      );
      final round = bodies.length;
      request.response.add(
        utf8.encode(
          _sse({
            'id': 'chatcmpl-$round',
            'model': 'test-model',
            'choices': [
              {
                'delta': {'content': round == 1 ? '她推开门' : '，走了进去。'},
                'finish_reason': null,
              },
            ],
          }),
        ),
      );
      request.response.add(
        utf8.encode(
          _sse({
            'id': 'chatcmpl-$round',
            'model': 'test-model',
            'choices': [
              {'delta': {}, 'finish_reason': round == 1 ? 'length' : 'stop'},
            ],
          }),
        ),
      );
      request.response.add(utf8.encode('data: [DONE]\n\n'));
      await request.response.close();
    });

    final baseUrl = 'http://${server.address.address}:${server.port}/v1';
    final result = await _collect(
      ChatApiService.sendMessageStream(
        config: _openAIConfig(baseUrl),
        modelId: 'test-model',
        messages: [
          {'role': 'user', 'content': '继续。'},
        ],
        continuation: const TavernContinuationPolicy(
          maxRounds: 1,
          nudge: '接着写。',
        ),
      ),
    );

    expect(bodies.length, 2);
    expect(result.text, '她推开门，走了进去。');
    expect(result.finishReason, 'stop');
    expect(result.model, 'test-model');

    final secondMessages = bodies[1]['messages'] as List;
    expect(secondMessages[secondMessages.length - 2]['role'], 'assistant');
    expect(secondMessages[secondMessages.length - 2]['content'], '她推开门');
    expect(secondMessages.last['role'], 'user');
    expect(secondMessages.last['content'], '接着写。');
  });

  test('stop finish is passed through without a second request', () async {
    var requests = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      await server.close(force: true);
    });

    server.listen((request) async {
      requests++;
      await utf8.decoder.bind(request).join();
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType(
        'text',
        'event-stream',
      );
      request.response.add(
        utf8.encode(
          _sse({
            'id': 'chatcmpl-1',
            'model': 'test-model',
            'choices': [
              {
                'delta': {'content': '完整句子。'},
                'finish_reason': 'stop',
              },
            ],
          }),
        ),
      );
      request.response.add(utf8.encode('data: [DONE]\n\n'));
      await request.response.close();
    });

    final baseUrl = 'http://${server.address.address}:${server.port}/v1';
    final result = await _collect(
      ChatApiService.sendMessageStream(
        config: _openAIConfig(baseUrl),
        modelId: 'test-model',
        messages: [
          {'role': 'user', 'content': '继续。'},
        ],
        continuation: const TavernContinuationPolicy(
          maxRounds: 2,
          nudge: '接着写。',
        ),
      ),
    );

    expect(requests, 1);
    expect(result.text, '完整句子。');
    expect(result.finishReason, 'stop');
  });
}
