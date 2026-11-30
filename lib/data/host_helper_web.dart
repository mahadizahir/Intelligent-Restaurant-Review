String getApiBaseUrl() {
  const configured = String.fromEnvironment(
    'RESTAURANT_API_BASE_URL',
    defaultValue: 'http://127.0.0.1:5000',
  );
  return configured.replaceFirst(RegExp(r'/+$'), '');
}

String getSentimentApiUrl() => '${getApiBaseUrl()}/predict';
