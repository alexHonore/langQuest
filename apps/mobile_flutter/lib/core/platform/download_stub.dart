bool get canDownloadFiles => false;

Future<bool> downloadTextFile(String fileName, String text, {String mimeType = 'application/json'}) async =>
    throw UnsupportedError('No file download on this platform');
