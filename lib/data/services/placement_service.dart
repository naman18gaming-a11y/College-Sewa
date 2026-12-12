import '../models/opportunity.dart';

/// Placement & internship data source for the Career screens.
///
/// This file previously shipped a 778-line fabricated dataset: invented
/// companies (`TechCorp Solutions`, `DataFlow Analytics`, `FinTech
/// Innovations`), invented ₹18–22 LPA packages, invented deadlines and
/// `example.com` "apply" links — presented by the Career dashboard as real
/// campus openings. Fabricated employer data must never reach students, so the
/// mock dataset has been removed entirely.
///
/// The service is intentionally empty until College Sewa has a real placements
/// source. [getAllOpportunities] returns no rows, and the Career dashboard
/// already renders its own empty state for that case, so the screens stay
/// reachable and simply have nothing to display.
class PlacementService {
  PlacementService._();

  static final PlacementService instance = PlacementService._();

  /// Wire this to the real placements backend when it exists. Until then the
  /// only honest answer is "no postings yet" — never invented ones.
  Future<List<Opportunity>> getAllOpportunities() async =>
      const <Opportunity>[];
}
