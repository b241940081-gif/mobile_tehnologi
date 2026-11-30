import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class LiveTrackingScreen extends StatelessWidget {
  final String orderId;

  const LiveTrackingScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Үйлчилгээний байршил'),
        backgroundColor: const Color(0xFF078FD3),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('order_tracking')
            .doc(orderId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Байршил авах боломжгүй байна.'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data?.data();

          if (data == null ||
              data['latitude'] is! num ||
              data['longitude'] is! num) {
            return const Center(
              child: Text('Provider-ийн байршил хүлээж байна...'),
            );
          }

          final position = LatLng(
            (data['latitude'] as num).toDouble(),
            (data['longitude'] as num).toDouble(),
          );

          final updatedAt = data['updatedAt'];

          final isFresh =
              updatedAt is Timestamp &&
              DateTime.now().difference(updatedAt.toDate()).inSeconds.abs() <=
                  60;

          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: const Color(0xFFEAF5FC),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: isFresh ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isFresh
                            ? 'Provider-ийн сүүлийн байршил'
                            : 'Байршлын мэдээлэл хуучирсан байна',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FlutterMap(
                  options: MapOptions(initialCenter: position, initialZoom: 15),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.tusgo_v2',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: position,
                          width: 60,
                          height: 60,
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.blue,
                            size: 48,
                          ),
                        ),
                      ],
                    ),
                    const RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution('© OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
