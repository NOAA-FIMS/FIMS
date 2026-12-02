#include "gtest/gtest.h"
#include "fims_vector.hpp"

TEST(VectorAtTime, BroadcastsAndPreservesReferences) {
  fims::Vector<double> scalar{2.0};
  scalar.at_time(2, 3) = 4;
  EXPECT_EQ(scalar[0], 4);
  const fims::Vector<double> annual{1, 2, 3};
  EXPECT_EQ(annual.at_time(2, 3), 3);
  auto copy = annual;
  EXPECT_EQ(copy.at_time(1, 3), 2);
  copy.resize(2);
  EXPECT_THROW(copy.at_time(0, 3), std::invalid_argument);
  copy.clear();
  EXPECT_THROW(copy.at_time(0, 3), std::invalid_argument);
}

TEST(VectorAtTime, RejectsInvalidDimensionsAndIndices) {
  fims::Vector<double> scalar{1};
  fims::Vector<double> annual{1, 2, 3};
  EXPECT_THROW(scalar.at_time(3, 3), std::out_of_range);
  EXPECT_THROW(scalar.at_time(0, 0), std::invalid_argument);
  EXPECT_THROW(annual.at_time(0, 2), std::invalid_argument);
  EXPECT_THROW(annual.at_time(3, 3), std::out_of_range);
}
