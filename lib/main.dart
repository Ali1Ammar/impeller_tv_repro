// Minimal reproduction: Impeller (OpenGL ES) stale/ghosted frames on
// TCL Android TV with PowerVR B-Series BXE-4-32.
//
// Symptom: navigating a TV-style grid (vertical list of horizontal carousels)
// with the D-pad, previous frames are NOT cleared -> old cards/rows stay
// ghosted above the new UI, upper rows appear to reappear, the UI shakes.
// Disabling Impeller (Skia) renders correctly.
//
// Run WITH Impeller (default) to see the bug:
//   flutter run --release -d <tv>
// Run WITHOUT Impeller to confirm the fix:
//   flutter run --release -d <tv> --no-enable-impeller
//
// No assets, no network, no third-party packages.
import 'package:flutter/material.dart';

void main() => runApp(const ReproApp());

class ReproApp extends StatelessWidget {
  const ReproApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Impeller TV Repro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

const int kRows = 12; // enough rows to force vertical scrolling
const int kCols = 20; // long carousels

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B12),
      body: SafeArea(
        child: FocusTraversalGroup(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 24),
            itemCount: kRows,
            itemBuilder: (context, row) => CarouselRow(row: row),
          ),
        ),
      ),
    );
  }
}

class CarouselRow extends StatelessWidget {
  const CarouselRow({super.key, required this.row});
  final int row;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 0, 12),
            child: Text('Collection ${row + 1}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          ),
          SizedBox(
            height: 190,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 32),
              itemCount: kCols,
              itemBuilder: (context, col) => FocusCard(row: row, col: col),
            ),
          ),
        ],
      ),
    );
  }
}

class FocusCard extends StatefulWidget {
  const FocusCard({super.key, required this.row, required this.col});
  final int row;
  final int col;
  @override
  State<FocusCard> createState() => _FocusCardState();
}

class _FocusCardState extends State<FocusCard> {
  bool _focused = false;

  // Per-card gradient — gradients + animated scale on focus stress the
  // Impeller GLES compositing/clear path where the ghosting shows up.
  List<Color> get _colors {
    final h = (widget.row * 37 + widget.col * 53) % 360;
    return [
      HSVColor.fromAHSV(1, h.toDouble(), 0.7, 0.9).toColor(),
      HSVColor.fromAHSV(1, (h + 40) % 360, 0.8, 0.5).toColor(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (f) => setState(() => _focused = f),
      autofocus: widget.row == 0 && widget.col == 0,
      child: Builder(builder: (context) {
        // Scroll this card into view when focused -> forces the vertical
        // list to move, which is when previous rows fail to clear.
        if (_focused) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              Scrollable.ensureVisible(context,
                  alignment: 0.5,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut);
            }
          });
        }
        return AnimatedScale(
          scale: _focused ? 1.12 : 1.0,
          duration: const Duration(milliseconds: 180),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 150,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _focused ? Colors.white : Colors.transparent,
                width: 3,
              ),
              boxShadow: _focused
                  ? [const BoxShadow(color: Colors.black87, blurRadius: 24, spreadRadius: 2)]
                  : null,
            ),
            child: Center(
              child: Text('${widget.row + 1}·${widget.col + 1}',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            ),
          ),
        );
      }),
    );
  }
}
