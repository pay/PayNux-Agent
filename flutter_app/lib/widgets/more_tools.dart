import 'package:flutter/material.dart';
import 'ares_card.dart';
import 'hermes_setup_card.dart';

/// Rarely used cards (Ares connection help, Hermes setup) tucked away so the
/// home screen stays short.
class MoreTools extends StatefulWidget {
  const MoreTools({super.key});

  @override
  State<MoreTools> createState() => _MoreToolsState();
}

class _MoreToolsState extends State<MoreTools> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'MORE  •  ARES & HERMES SETUP',
                    style: TextStyle(
                      color: Color(0xFF8A94A3),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(
                    Icons.expand_more,
                    color: Color(0xFF8A94A3),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_open) ...[
          const SizedBox(height: 6),
          const AresCard(),
          const SizedBox(height: 12),
          const HermesSetupCard(),
        ],
      ],
    );
  }
}
