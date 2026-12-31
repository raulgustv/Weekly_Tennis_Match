import 'dart:io';

// Generate native platform hosts with the installed Flutter SDK without
// touching lib/, pubspec.yaml, assets/ or the React/Node projects.
Future<void> main(List<String> args) async {
  final project = File.fromUri(Platform.script).parent.parent;
  final root = project.path;
  final android = Directory('$root/android');
  final ios = Directory('$root/ios');
  if (android.existsSync() || ios.existsSync()) {
    if (!args.contains('--harden-existing')) {
      stderr.writeln('Native host already exists. Run with --harden-existing to apply manifest settings without replacing files.');
      exitCode = 1;
      return;
    }
  } else {
    final tmp = Directory.systemTemp.createTempSync('mtc_mobile_');
    try {
      final result = await Process.run('flutter', [
        'create', '--no-pub', '--platforms=android,ios',
        '--project-name=mtc_mobile', '--org=es.madridtenniscommunity',
        '${tmp.path}/mtc_mobile',
      ], runInShell: Platform.isWindows);
      stdout.write(result.stdout);
      if (result.exitCode != 0) {
        stderr.write(result.stderr);
        exitCode = result.exitCode;
        return;
      }
      for (final platform in ['android','ios']) {
        await copyDirectory(Directory('${tmp.path}/mtc_mobile/$platform'),Directory('$root/$platform'));
      }
    } finally { tmp.deleteSync(recursive:true); }
  }
  if (!Platform.isWindows) {
    final chmod = await Process.run('chmod', ['+x', '$root/android/gradlew']);
    if (chmod.exitCode != 0) throw StateError('Unable to prepare Android Gradle wrapper.');
  }
  final manifest = File('$root/android/app/src/main/AndroidManifest.xml');
  if (!manifest.existsSync()) throw StateError('Android host missing.');
  var xml = manifest.readAsStringSync();
  if (!xml.contains('android.permission.INTERNET')) {
    xml = xml.replaceFirst('<application','<uses-permission android:name="android.permission.INTERNET" />\n    <application');
  }
  final opening = RegExp(r'<application\b[^>]*>', multiLine:true).firstMatch(xml);
  if(opening==null)throw StateError('Android application element missing.');
  var tag=opening.group(0)!;
  for(final entry in {'usesCleartextTraffic':'false','allowBackup':'false','label':'Madrid Tennis Community'}.entries){
    final attr=RegExp('android:${entry.key}="[^"]*"');
    if(attr.hasMatch(tag)){
      tag=tag.replaceFirst(attr,'android:${entry.key}="${entry.value}"');
    }else{
      tag=tag.replaceFirst('<application','<application\n        android:${entry.key}="${entry.value}"');
    }
  }
  xml=xml.replaceRange(opening.start,opening.end,tag);
  manifest.writeAsStringSync(xml);
  final plist = File('$root/ios/Runner/Info.plist');
  if (!plist.existsSync()) throw StateError('iOS host missing.');
  var info=plist.readAsStringSync();
  final nameTag=RegExp(r'<key>CFBundleDisplayName</key>\s*<string>[^<]*</string>');
  if (nameTag.hasMatch(info)) {
    info=info.replaceFirst(nameTag,'<key>CFBundleDisplayName</key>\n\t<string>Madrid Tennis Community</string>');
  }
  // TLS uses platform defaults. Do not introduce any ATS exceptions.
  if (info.contains('NSAppTransportSecurity')) {
    throw StateError('Review existing iOS ATS settings before building.');
  }
  plist.writeAsStringSync(info);
  stdout.writeln('Native hosts ready. Run flutter pub get, flutter analyze, flutter test, then flutter run.');
}

Future<void> copyDirectory(Directory source,Directory target) async{
  await target.create(recursive:true);
  await for(final entity in source.list(recursive:false,followLinks:false)){
    final name=entity.uri.pathSegments.where((p)=>p.isNotEmpty).last;
    if(entity is Directory){
      await copyDirectory(entity,Directory('${target.path}/$name'));
    }else if(entity is File){
      await entity.copy('${target.path}/$name');
    }
  }
}
