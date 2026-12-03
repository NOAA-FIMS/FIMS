/**
 * @file double_logistic.hpp
 * @brief Declares the DoubleLogisticSelectivity class which implements the
 * double logistic function from fims_math in the selectivity module.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef POPULATION_DYNAMICS_SELECTIVITY_DOUBLE_LOGISTIC_HPP
#define POPULATION_DYNAMICS_SELECTIVITY_DOUBLE_LOGISTIC_HPP

#include "common/fims_math.hpp"
#include "common/fims_vector.hpp"
#include "selectivity_base.hpp"

namespace fims_popdy {

/**
 * @brief Calculates relative selectivity as a double logistic function of age
 *
 * \f[
 * S(x) = \frac{1.0}{1.0 + \exp(-1.0 * slope_{asc} (x -
 * inflection\_point_{asc}))} \left(1.0-\frac{1.0}{1.0 + \exp(-1.0 *
 * slope_{desc} (x - inflection\_point_{desc}))} \right) \f]
 *
 * where:
 * - \f$S(x)\f$ is dimensionless relative selectivity.
 * - \f$x\f$ is the age being evaluated.
 * - \f$inflection\_point_{asc}\f$ is the age on the ascending limb where
 *  selectivity equals 0.5.
 * - \f$inflection\_point_{desc}\f$ is the age on the descending limb where
 *  selectivity equals 0.5.
 * - \f$slope_{asc}\f$ is the slope coefficient for the ascending limb,
 *   in inverse age units.
 * - \f$slope_{desc}\f$ is the slope coefficient for the descending limb,
 *   in inverse age units.
 *
 * @par Assumptions
 * The ascending and descending limb interpretations assume positive
 * slope coefficients.
 * The input and inflection points must use consistent units.
 */
template <typename Type>
struct DoubleLogisticSelectivity : public SelectivityBase<Type> {
  /**
   * @brief The age at which selectivity on the ascending limb is 0.5.
   * @details Overall selectivity is below 0.5 at this point because it is the
   * product of both limbs.
   */
  fims::Vector<Type> inflection_point_asc;
  /**
   * @brief How quickly selectivity rises on the ascending limb; larger values
   * give a steeper, more knife-edge rise.
   * @details Scalar multiplier applied to the difference between x and
   * inflection_point_asc on the ascending limb.
   */
  fims::Vector<Type> slope_asc;
  /**
   * @brief The age at which selectivity on the descending limb is 0.5.
   * @details Overall selectivity is below 0.5 at this point because it is the
   * product of both limbs.
   */
  fims::Vector<Type> inflection_point_desc;
  /**
   * @brief How quickly selectivity falls on the descending limb; larger values
   * give a steeper decline.
   * @details Scalar multiplier applied to the difference between x and
   * inflection_point_desc on the descending limb.
   */
  fims::Vector<Type> slope_desc;

  DoubleLogisticSelectivity() : SelectivityBase<Type>() {}

  virtual ~DoubleLogisticSelectivity() {}

  /**
   * @brief Calculates relative selectivity at the supplied age using a double
   * logistic function.
   * @param x  The independent variable in the double logistic function (e.g.,
   * age or size in selectivity).
   * @return Dimensionless relative selectivity
   */
  virtual const Type evaluate(const Type& x) {
    return fims_math::double_logistic<Type>(
        inflection_point_asc[0], slope_asc[0], inflection_point_desc[0],
        slope_desc[0], x);
  }

  /**
   * @copydoc DoubleLogisticSelectivity::evaluate(const Type &x)
   * @param pos Zero-based position index, e.g., which year. If a parameter
   * vector contains only one element, that element is used, as when
   * selectivity is not time-varying. Otherwise, the specified position
   * is used, and an out-of-bounds index throws an error.
   */
  virtual const Type evaluate(const Type& x, size_t pos) {
    return fims_math::double_logistic<Type>(
        inflection_point_asc.get_force_scalar(pos),
        slope_asc.get_force_scalar(pos),
        inflection_point_desc.get_force_scalar(pos),
        slope_desc.get_force_scalar(pos), x);
  }
};

}  // namespace fims_popdy

#endif /* POPULATION_DYNAMICS_SELECTIVITY_DOUBLE_LOGISTIC_HPP */
