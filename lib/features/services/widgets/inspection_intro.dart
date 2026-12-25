import 'package:flutter/material.dart';

class InspectionIntro extends StatelessWidget {
  const InspectionIntro({
    super.key,
    required this.onBook,
    required this.onPhoto,
    this.photoCount = 0,
    this.uploadStatus,
  });

  final VoidCallback onBook;
  final VoidCallback? onPhoto;
  final int photoCount;
  final String? uploadStatus;

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF1864E8);
    const radius = BorderRadius.all(Radius.circular(18));
    final caption =
        uploadStatus ??
        (photoCount == 0
            ? 'Add a photo for an estimate'
            : '$photoCount ${photoCount == 1 ? "photo" : "photos"} added · Review in Photos');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF0B2545),
            borderRadius: radius,
            image: DecorationImage(
              image: AssetImage('assets/images/inspection_villa.jpg'),
              fit: BoxFit.cover,
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 250),
            alignment: Alignment.bottomLeft,
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x030B2545),
                  Color(0xAA081E3B),
                  Color(0xF0061D40),
                ],
                stops: [0, .46, 1],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HOME INSPECTIONS',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text.rich(
                  TextSpan(
                    text: 'What needs\n',
                    children: [
                      TextSpan(
                        text: 'attention?',
                        style: TextStyle(
                          fontStyle: FontStyle.italic,
                          color: Color(0xFFCAE3FF),
                        ),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 33,
                    height: 1.06,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 17),
                FilledButton(
                  onPressed: onBook,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 10,
                    ),
                    backgroundColor: Colors.white,
                    foregroundColor: blue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'Book an inspection',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: blue,
          borderRadius: radius,
          child: InkWell(
            onTap: onPhoto,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  const Icon(
                    Icons.camera_alt_outlined,
                    size: 26,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Show us the damage',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          caption,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (uploadStatus != null)
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else if (onPhoto != null)
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 21,
                      color: Colors.white,
                    )
                  else
                    const Icon(Icons.check_circle_outline, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
