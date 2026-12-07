import { useEffect, useMemo, useState } from "react";

// Fetch JSON from the API and turn unsuccessful responses into user-displayable errors.
const requestJson = async (url, options) => {
  const response = await fetch(url, options);
  const data = await response.json();
  if (!response.ok) {
    throw new Error(data.message || "The request could not be completed.");
  }
  return data;
};

const emptyNutrition = { calories: 0, protein: 0, carbs: 0, fat: 0 };

// Keep nutrition values readable while removing unnecessary trailing zeroes.
const formatAmount = (value) => Number(value || 0).toFixed(2).replace(/\.00$/, "");

// Display the same four nutrition totals for food items and meals.
function NutritionSummary({ nutrition }) {
  return (
    <dl className="nutrition-summary">
      <div><dt>Calories</dt><dd>{formatAmount(nutrition.calories)} kcal</dd></div>
      <div><dt>Protein</dt><dd>{formatAmount(nutrition.protein)} g</dd></div>
      <div><dt>Carbs</dt><dd>{formatAmount(nutrition.carbs)} g</dd></div>
      <div><dt>Fat</dt><dd>{formatAmount(nutrition.fat)} g</dd></div>
    </dl>
  );
}

// Owns the demo page's fetched data, current meal selection, and save status.
function App() {
  const [foodItems, setFoodItems] = useState([]);
  const [selectedQuantities, setSelectedQuantities] = useState({});
  const [createdMeals, setCreatedMeals] = useState([]);
  const [mealName, setMealName] = useState("");
  const [mealPeriod, setMealPeriod] = useState("lunch");
  const [collapsedDiningHalls, setCollapsedDiningHalls] = useState({});
  const [isLoading, setIsLoading] = useState(true);
  const [isMenuLoading, setIsMenuLoading] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const [deletingMealId, setDeletingMealId] = useState(null);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  // Load today's lunch menu and saved meals together when the page first opens.
  useEffect(() => {
    const loadPageData = async () => {
      try {
        const [menu, meals] = await Promise.all([
          requestJson("/api/menu/availability?meal_period=lunch"),
          requestJson("/api/meals")
        ]);
        setFoodItems(menu);
        setCreatedMeals(meals);
      } catch (requestError) {
        setError(requestError.message || "Unable to load food and meal data.");
      } finally {
        setIsLoading(false);
      }
    };

    loadPageData();
  }, []);

  const uniqueFoodItems = useMemo(() => [...new Map(
    foodItems.map((foodItem) => [foodItem.food_item_id, foodItem])
  ).values()], [foodItems]);

  const diningHallGroups = useMemo(() => {
    const groups = new Map();
    for (const foodItem of foodItems) {
      if (!groups.has(foodItem.dining_hall_id)) {
        groups.set(foodItem.dining_hall_id, {
          diningHallId: foodItem.dining_hall_id,
          name: foodItem.dining_hall_name,
          foodItems: []
        });
      }
      groups.get(foodItem.dining_hall_id).foodItems.push(foodItem);
    }

    return [...groups.values()]
      .map((group) => ({
        ...group,
        foodItems: group.foodItems.sort((a, b) => a.name.localeCompare(b.name))
      }))
      .sort((a, b) => a.name.localeCompare(b.name));
  }, [foodItems]);

  // Resolve selected IDs to unique food records even when offered at multiple halls.
  const selectedFoodItems = useMemo(() => uniqueFoodItems
    .filter((foodItem) => selectedQuantities[foodItem.food_item_id])
    .map((foodItem) => ({
      ...foodItem,
      quantity: selectedQuantities[foodItem.food_item_id]
    })), [uniqueFoodItems, selectedQuantities]);

  // Derive totals from the selected records so they stay in sync as quantities change.
  const currentNutrition = useMemo(() => selectedFoodItems.reduce((totals, foodItem) => {
    totals.calories += Number(foodItem.calories || 0) * foodItem.quantity;
    totals.protein += Number(foodItem.protein_g || 0) * foodItem.quantity;
    totals.carbs += Number(foodItem.carbs_g || 0) * foodItem.quantity;
    totals.fat += Number(foodItem.fat_g || 0) * foodItem.quantity;
    return totals;
  }, { ...emptyNutrition }), [selectedFoodItems]);

  // Adjust one food's quantity, removing it from the selection when it reaches zero.
  const changeQuantity = (foodItemId, amount) => {
    setSelectedQuantities((current) => {
      const quantity = (current[foodItemId] || 0) + amount;
      if (quantity <= 0) {
        const next = { ...current };
        delete next[foodItemId];
        return next;
      }
      return { ...current, [foodItemId]: quantity };
    });
    setNotice("");
    setError("");
  };

  const toggleDiningHall = (diningHallId) => {
    setCollapsedDiningHalls((current) => ({
      ...current,
      [diningHallId]: !current[diningHallId]
    }));
  };

  const changeMealPeriod = async (event) => {
    const nextMealPeriod = event.target.value;
    if (nextMealPeriod === mealPeriod || isMenuLoading) return;

    const previousMealPeriod = mealPeriod;
    setMealPeriod(nextMealPeriod);
    setIsMenuLoading(true);
    setError("");
    setNotice("");
    try {
      const menu = await requestJson(
        `/api/menu/availability?meal_period=${encodeURIComponent(nextMealPeriod)}`
      );
      const availableIds = new Set(menu.map((foodItem) => foodItem.food_item_id));
      const removedCount = Object.keys(selectedQuantities)
        .filter((foodItemId) => !availableIds.has(Number(foodItemId))).length;

      setFoodItems(menu);
      setSelectedQuantities((current) => Object.fromEntries(
        Object.entries(current).filter(([foodItemId]) => availableIds.has(Number(foodItemId)))
      ));
      if (removedCount > 0) {
        setNotice(`Removed ${removedCount} item${removedCount === 1 ? "" : "s"} not available for ${nextMealPeriod}.`);
      }
    } catch (requestError) {
      setMealPeriod(previousMealPeriod);
      setError(requestError.message || `Unable to load the ${nextMealPeriod} menu.`);
    } finally {
      setIsMenuLoading(false);
    }
  };

  // Save the selection and meal period; the server recalculates totals and availability.
  const createMeal = async () => {
    if (selectedFoodItems.length === 0 || isSaving) return;

    setIsSaving(true);
    setError("");
    setNotice("");
    try {
      const createdMeal = await requestJson("/api/meals", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          mealName,
          mealPeriod,
          foodItems: selectedFoodItems.map(({ food_item_id, quantity }) => ({
            food_item_id,
            quantity
          }))
        })
      });

      setCreatedMeals((currentMeals) => [
        {
          ...createdMeal,
          food_items: selectedFoodItems.map(({ food_item_id, name, quantity }) => ({
            food_item_id,
            name,
            quantity
          }))
        },
        ...currentMeals.filter((meal) => meal.meal_id !== createdMeal.meal_id)
      ]);

      // Start a fresh meal after adding the saved meal to the list immediately.
      setSelectedQuantities({});
      setMealName("");
      setNotice("Meal created.");
    } catch (requestError) {
      setError(requestError.message || "Unable to create the meal.");
    } finally {
      setIsSaving(false);
    }
  };

  const deleteMeal = async (meal) => {
    if (deletingMealId !== null || !window.confirm(`Delete "${meal.meal_name}"?`)) return;

    setDeletingMealId(meal.meal_id);
    setError("");
    setNotice("");
    try {
      await requestJson(`/api/meals/${meal.meal_id}`, { method: "DELETE" });
      setCreatedMeals((currentMeals) => currentMeals.filter((item) => item.meal_id !== meal.meal_id));
      setNotice("Meal deleted.");
    } catch (requestError) {
      setError(requestError.message || "Unable to delete the meal.");
    } finally {
      setDeletingMealId(null);
    }
  };

  return (
    <main className="demo-page">
      <header className="page-header">
        <h1>MealsUCraft</h1>
      </header>

      {error && <p className="notice notice-error" role="alert">{error}</p>}
      {notice && <p className="notice notice-success" role="status">{notice}</p>}
      {isLoading ? (
        <p className="loading-message" role="status">Loading food and meal data…</p>
      ) : (
        <div className="demo-layout">
          <section className="panel food-panel" aria-labelledby="food-heading">
            <div className="section-heading food-section-heading">
              <div>
                <p className="eyebrow">Today's menu</p>
                <h2 id="food-heading">Food items</h2>
              </div>
              <div className="food-menu-controls">
                <label htmlFor="meal-period">Meal time</label>
                <select
                  id="meal-period"
                  value={mealPeriod}
                  onChange={changeMealPeriod}
                  disabled={isMenuLoading}
                >
                  <option value="lunch">Lunch</option>
                  <option value="dinner">Dinner</option>
                </select>
                <span className="item-count">{uniqueFoodItems.length} items</span>
              </div>
            </div>
            {isMenuLoading ? (
              <p className="loading-message" role="status">Loading {mealPeriod} menu…</p>
            ) : diningHallGroups.length === 0 ? (
              <p className="empty-message">No food items are available for {mealPeriod} today.</p>
            ) : (
              <div className="food-list">
                {diningHallGroups.map((group) => (
                  <section className="dining-hall-group" key={group.diningHallId}>
                    <div className="dining-hall-heading">
                      <h3>{group.name}</h3>
                      <button
                        className="hall-toggle"
                        type="button"
                        aria-expanded={!collapsedDiningHalls[group.diningHallId]}
                        aria-controls={`dining-hall-food-${group.diningHallId}`}
                        onClick={() => toggleDiningHall(group.diningHallId)}
                      >
                        {collapsedDiningHalls[group.diningHallId] ? "Show items +" : "Hide items −"}
                      </button>
                    </div>
                    <div
                      className="dining-hall-food-list"
                      id={`dining-hall-food-${group.diningHallId}`}
                      hidden={Boolean(collapsedDiningHalls[group.diningHallId])}
                    >
                      {group.foodItems.map((foodItem) => (
                        <article
                          className="food-card"
                          key={`${group.diningHallId}-${foodItem.food_item_id}`}
                        >
                          <div className="food-card-heading">
                            <div>
                              <h4>{foodItem.name}</h4>
                              <p className="serving-size">Serving: {foodItem.serving_size || "Not specified"}</p>
                            </div>
                            <button
                              className="button button-secondary"
                              type="button"
                              disabled={isMenuLoading}
                              onClick={() => changeQuantity(foodItem.food_item_id, 1)}
                            >
                              Add to meal
                            </button>
                          </div>
                          <NutritionSummary nutrition={{
                            calories: foodItem.calories,
                            protein: foodItem.protein_g,
                            carbs: foodItem.carbs_g,
                            fat: foodItem.fat_g
                          }} />
                          <div className="food-details">
                            <p><strong>Allergens:</strong> {foodItem.allergen_info || "None listed"}</p>
                            <p><strong>Dietary tags:</strong> {foodItem.dietary_tags || "None listed"}</p>
                          </div>
                        </article>
                      ))}
                    </div>
                  </section>
                ))}
              </div>
            )}
          </section>

          <div className="right-column">
            <section className="panel current-meal-panel" aria-labelledby="current-meal-heading">
              <div className="section-heading">
                <div>
                  <p className="eyebrow">Your selection</p>
                  <h2 id="current-meal-heading">Current meal</h2>
                </div>
                <span className="item-count">
                  {selectedFoodItems.reduce((count, item) => count + item.quantity, 0)} items
                </span>
              </div>

              <div className="meal-name-field">
                <label htmlFor="meal-name">Meal name (optional)</label>
                <input
                  id="meal-name"
                  type="text"
                  maxLength={150}
                  value={mealName}
                  placeholder="Leave blank to use the default name"
                  onChange={(event) => setMealName(event.target.value)}
                />
              </div>

              {selectedFoodItems.length === 0 ? (
                <p className="empty-message">Add a food item to start your meal.</p>
              ) : (
                <ul className="selected-list">
                  {selectedFoodItems.map((foodItem) => (
                    <li key={foodItem.food_item_id}>
                      <div>
                        <strong>{foodItem.name}</strong>
                        <span className="selected-calories">{formatAmount(foodItem.calories)} kcal each</span>
                      </div>
                      <div className="quantity-control" aria-label={`${foodItem.name} quantity`}>
                        <button
                          type="button"
                          aria-label={`Remove one ${foodItem.name}`}
                          disabled={isMenuLoading}
                          onClick={() => changeQuantity(foodItem.food_item_id, -1)}
                        >−</button>
                        <span>{foodItem.quantity}</span>
                        <button
                          type="button"
                          aria-label={`Add one ${foodItem.name}`}
                          disabled={isMenuLoading}
                          onClick={() => changeQuantity(foodItem.food_item_id, 1)}
                        >+</button>
                      </div>
                    </li>
                  ))}
                </ul>
              )}

              <div className="current-totals">
                <h3>Combined nutrition</h3>
                <NutritionSummary nutrition={currentNutrition} />
              </div>
              <button
                className="button button-primary create-button"
                type="button"
                disabled={selectedFoodItems.length === 0 || isSaving || isMenuLoading}
                onClick={createMeal}
              >
                {isSaving ? "Creating meal…" : "Create meal"}
              </button>
            </section>

            <section className="panel created-meals-panel" aria-labelledby="created-meals-heading">
              <div className="section-heading">
                <div>
                  <p className="eyebrow">Meal history</p>
                  <h2 id="created-meals-heading">Created meals</h2>
                </div>
                <span className="item-count">{createdMeals.length} meals</span>
              </div>
              {createdMeals.length === 0 ? (
                <p className="empty-message">Your created meals will appear here.</p>
              ) : (
                <div className="created-meal-list">
                  {createdMeals.map((meal) => (
                    <article className="created-meal" key={meal.meal_id}>
                      <div className="created-meal-heading">
                        <h3>{meal.meal_name}</h3>
                        <button
                          className="button button-danger"
                          type="button"
                          disabled={deletingMealId !== null}
                          onClick={() => deleteMeal(meal)}
                        >
                          {deletingMealId === meal.meal_id ? "Deleting…" : "Delete"}
                        </button>
                      </div>
                      <p className="meal-food-names">
                        {meal.food_items?.length
                          ? meal.food_items.map((item) => `${item.name}${item.quantity > 1 ? ` × ${item.quantity}` : ""}`).join(", ")
                          : "No food items"}
                      </p>
                      <p className="meal-period-label">
                        <strong>Meal time:</strong> {meal.meal_period === "dinner" ? "Dinner" : "Lunch"}
                      </p>
                      <p className="best-dining-hall">
                        <strong>Best dining hall today:</strong>{" "}
                        {meal.best_dining_hall_location || "No dining hall location available"}
                      </p>
                      <NutritionSummary nutrition={{
                        calories: meal.total_calories,
                        protein: meal.total_protein,
                        carbs: meal.total_carbs,
                        fat: meal.total_fat
                      }} />
                    </article>
                  ))}
                </div>
              )}
            </section>
          </div>
        </div>
      )}
    </main>
  );
}

export default App;
