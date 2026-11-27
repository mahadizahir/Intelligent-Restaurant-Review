import 'dart:io';

String getApiBaseUrl() {
  if (Platform.isAndroid) {
    return 'http://10.0.2.2:5000';
  }
  return 'http://127.0.0.1:5000';
}

String getSentimentApiUrl() => '${getApiBaseUrl()}/predict';
