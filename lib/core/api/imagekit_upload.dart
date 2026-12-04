import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'api_config.dart';

class ImageKitUploadException implements Exception {
  ImageKitUploadException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ImageKitUploadResult {
  const ImageKitUploadResult({
    required this.url,
    this.fileId,
    this.name,
  });

  final String url;
  final String? fileId;
  final String? name;
}

/// Uploads invoice / receipt images to ImageKit via SaaS auth params.
class ImageKitUpload {
  ImageKitUpload({http.Client? httpClient, String? baseUrl})
      : _http = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _http;
  final String _baseUrl;

  Future<Map<String, dynamic>> _auth() async {
    final res = await _http.get(
      Uri.parse('$_baseUrl/api/app/imagekit-auth'),
      headers: const {'Accept': 'application/json'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ImageKitUploadException(
        'Could not get ImageKit auth (${res.statusCode})',
      );
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Returns the CDN URL. Keeps going only with a real file on disk.
  Future<ImageKitUploadResult> uploadReceipt(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw ImageKitUploadException('Receipt file not found');
    }

    final auth = await _auth();
    final publicKey = auth['publicKey'] as String?;
    final signature = auth['signature'] as String?;
    final token = auth['token'] as String?;
    final expire = auth['expire'];
    final folder = (auth['folder'] as String?) ?? 'fintrack/receipts';

    if (publicKey == null || signature == null || token == null || expire == null) {
      throw ImageKitUploadException('Invalid ImageKit auth response');
    }

    final fileName =
        'receipt_${DateTime.now().millisecondsSinceEpoch}${p.extension(filePath)}';

    final req = http.MultipartRequest(
      'POST',
      Uri.parse('https://upload.imagekit.io/api/v1/files/upload'),
    );
    req.fields.addAll({
      'publicKey': publicKey,
      'signature': signature,
      'expire': '$expire',
      'token': token,
      'fileName': fileName,
      'folder': folder,
      'useUniqueFileName': 'true',
    });
    req.files.add(await http.MultipartFile.fromPath('file', filePath));

    final streamed = await _http.send(req);
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw ImageKitUploadException(
        'ImageKit upload failed (${streamed.statusCode}): $body',
      );
    }

    final data = jsonDecode(body) as Map<String, dynamic>;
    final url = data['url'] as String?;
    if (url == null || url.isEmpty) {
      throw ImageKitUploadException('ImageKit did not return a URL');
    }
    return ImageKitUploadResult(
      url: url,
      fileId: data['fileId'] as String?,
      name: data['name'] as String?,
    );
  }
}
