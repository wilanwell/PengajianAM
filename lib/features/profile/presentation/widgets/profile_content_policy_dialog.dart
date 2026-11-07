import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';

const profileContentPolicy =
    'Gunakan hanya foto yang anda berhak kongsi. Foto bogel atau seksual, keganasan, kebencian, buli, penyamaran dan pelanggaran privasi adalah dilarang. Jika anda menyertai ranking, pengguna lain boleh melihat dan melaporkan foto anda. Moderator boleh membuang foto atau menyekat muat naik. Anda boleh melapor, menyekat pengguna atau membuat rayuan melalui Keselamatan komuniti.';

Future<bool> showProfileContentPolicyDialog(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Peraturan foto profil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(profileContentPolicy),
              TextButton(
                onPressed: () => context.pushNamed(RouteNames.termsOfUse),
                child: const Text('Baca Terma Penggunaan'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Saya Setuju & Muat Naik'),
          ),
        ],
      ),
    ) ==
    true;
