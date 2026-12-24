import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Mirrors `abiCodes` in android/app/build.gradle.kts:72.
/// Each split APK's version code is `buildNumber * 10 + abiCode`.
const Map<int, String> kAbiNames = {
  1: 'armeabi-v7a',
  2: 'arm64-v8a',
  3: 'x86_64',
};

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About Momentum')),
      body: FutureBuilder<PackageInfo>(
        future: _packageInfo,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load app details.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final info = snapshot.data!;
          final versionCode = int.tryParse(info.buildNumber) ?? 0;
          final isSplitApk = versionCode > 9;
          final buildNumber = isSplitApk ? versionCode ~/ 10 : versionCode;
          final architecture = isSplitApk
              ? kAbiNames[versionCode % 10] ?? 'Unknown'
              : 'Universal';

          final details = [
            ('Version', info.version),
            ('Version code', '$versionCode'),
            ('Build number', '$buildNumber'),
            ('Architecture', architecture),
          ];

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: details.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (context, index) {
              final (label, value) = details[index];
              return ListTile(
                title: Text(label),
                trailing: Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
