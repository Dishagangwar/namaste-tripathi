import 'package:namaste_tripathi/bloc/provider/provider_cubit.dart';
import 'package:namaste_tripathi/data/provider_models.dart';

/// A filled-in workspace for tests.
ProviderState sampleProviderState(DateTime now) {
    DateTime at(int dayOffset, int hour) =>
        DateTime(now.year, now.month, now.day + dayOffset, hour);

    JobRequest done(
      String id,
      String who,
      String what,
      int daysAgo,
      double amount,
    ) => JobRequest(
      id: id,
      customer: who,
      service: what,
      scheduledFor: at(-daysAgo, 11),
      address: 'Rajnagar Extension',
      amount: amount,
      status: JobStatus.completed,
      completedAt: at(-daysAgo, 13),
    );

    return ProviderState(
      available: true,
      business: const BusinessProfile(
        businessName: 'Tripathi Home Care',
        category: 'Home Services',
        about: 'Trusted repairs and maintenance for homes across the city.',
        area: 'Rajnagar Extension and nearby sectors',
      ),
      services: const [
        OfferedService(
          id: 's1',
          name: 'Pipe leak repair',
          price: 450,
          minutes: 60,
        ),
        OfferedService(
          id: 's2',
          name: 'Fan installation',
          price: 300,
          minutes: 45,
        ),
        OfferedService(
          id: 's3',
          name: 'Full home deep clean',
          price: 2200,
          minutes: 240,
        ),
        OfferedService(
          id: 's4',
          name: 'Geyser service',
          price: 600,
          minutes: 60,
          active: false,
        ),
      ],
      reviews: const [
        ProviderReview(
          customer: 'Neha Verma',
          rating: 5,
          comment: 'Arrived on time and fixed the leak in under an hour.',
          when: '2 days ago',
        ),
        ProviderReview(
          customer: 'Rohit Sharma',
          rating: 4,
          comment: 'Good work, a little late but he called ahead.',
          when: '1 week ago',
        ),
        ProviderReview(
          customer: 'Priya Singh',
          rating: 5,
          comment: 'Very professional and left everything tidy.',
          when: '2 weeks ago',
        ),
      ],
      jobs: [
        JobRequest(
          id: 'j1',
          customer: 'Aarav Mehta',
          service: 'Pipe leak repair',
          scheduledFor: at(0, 16),
          address: 'B-14, Diya Green City',
          amount: 450,
          notes: 'Kitchen sink is dripping constantly.',
        ),
        JobRequest(
          id: 'j2',
          customer: 'Kavya Nair',
          service: 'Full home deep clean',
          scheduledFor: at(1, 10),
          address: '22, Lake View Apartments',
          amount: 2200,
          notes: '3 BHK, please bring your own supplies.',
        ),
        JobRequest(
          id: 'j3',
          customer: 'Imran Khan',
          service: 'Fan installation',
          scheduledFor: at(0, 18),
          address: '7, Sector 4',
          amount: 300,
          status: JobStatus.accepted,
        ),
        done('j4', 'Neha Verma', 'Pipe leak repair', 0, 450),
        done('j5', 'Rohit Sharma', 'Fan installation', 1, 300),
        done('j6', 'Priya Singh', 'Full home deep clean', 2, 2200),
        done('j7', 'Sanjay Gupta', 'Pipe leak repair', 4, 450),
        done('j8', 'Meera Joshi', 'Fan installation', 5, 300),
        done('j9', 'Dev Malhotra', 'Pipe leak repair', 6, 450),
      ],
    );
  }
