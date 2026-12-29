import 'package:flutter/material.dart';

class PremiumAiPage extends StatelessWidget {
  const PremiumAiPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF12101E) : const Color(0xFFF5F3FB),
      appBar: AppBar(
        title: const Text('Premium AI'),
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  Text(
                    'Pelan Tutor AI',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pelan semasa anda ialah Basic.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  LayoutBuilder(
                    builder: (context, size) {
                      const basic = _PlanCard(premium: false);
                      const premium = _PlanCard(premium: true);
                      if (size.maxWidth < 268 ||
                          MediaQuery.textScalerOf(context).scale(14) > 17) {
                        return const Column(
                          children: [
                            IntrinsicHeight(child: basic),
                            SizedBox(height: 20),
                            IntrinsicHeight(child: premium),
                          ],
                        );
                      }
                      return const IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(top: 14),
                                child: basic,
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(child: premium),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Pembelian Premium belum dibuka.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.premium});
  final bool premium;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = premium
        ? const [Color(0xFFCA075B), Color(0xFFED3757), Color(0xFFFF9257)]
        : const [Color(0xFF800983), Color(0xFFC00C64), Color(0xFFFF3557)];
    final accent = dark ? const Color(0xFFFF98B6) : colors.first;
    final features = premium
        ? const ['Akses Tutor AI', 'Lebih banyak soalan']
        : const ['Akses Tutor AI', '5 soalan percuma'];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF242135) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: .12),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          ClipPath(
            clipper: const _BannerClipper(),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                8,
                premium ? 26 : 19,
                8,
                premium ? 38 : 31,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    premium
                        ? Icons.workspace_premium_rounded
                        : Icons.school_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    premium ? 'PREMIUM' : 'BASIC',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      premium ? 'RM30.99' : 'RM0',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        letterSpacing: -1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Butiran',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: accent,
              fontSize: 16,
            ),
          ),
          Container(
            width: 30,
            height: 2,
            margin: const EdgeInsets.only(top: 6, bottom: 18),
            color: accent,
          ),
          for (final feature in features)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_rounded, size: 18, color: accent),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      feature,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              premium
                  ? 'Kuota Premium akan diumumkan nanti.'
                  : 'Tunggu 24 jam selepas kuota habis.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: dark ? Colors.white70 : Colors.black54,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
          const Spacer(),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(10, 22, 10, 18),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              premium ? 'Akan Datang' : 'Pelan Semasa',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerClipper extends CustomClipper<Path> {
  const _BannerClipper();

  @override
  Path getClip(Size size) {
    final y = size.height - 14;
    final x = size.width / 2;
    return Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, y)
      ..lineTo(x + 15, y)
      ..lineTo(x, size.height)
      ..lineTo(x - 15, y)
      ..lineTo(0, y)
      ..close();
  }

  @override
  bool shouldReclip(_BannerClipper oldClipper) => false;
}
