CREATE TABLE IF NOT EXISTS public.users (
	user_id SERIAL PRIMARY KEY,
	first_name VARCHAR(100) NOT NULL,
	last_name VARCHAR(100) NOT NULL,
	email VARCHAR(255) NOT NULL UNIQUE,
	role VARCHAR(50) NOT NULL DEFAULT 'student',
	created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.dining_halls (
	dining_hall_id SERIAL PRIMARY KEY,
	name VARCHAR(150) NOT NULL,
	location VARCHAR(255),
	latitude DECIMAL(9,6),
	longitude DECIMAL(9,6),
	opening_hours VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS public.food_items (
	food_item_id SERIAL PRIMARY KEY,
	name VARCHAR(150) NOT NULL,
	serving_size VARCHAR(100),
	calories INT,
	protein_g DECIMAL(6,2),
	carbs_g DECIMAL(6,2),
	fat_g DECIMAL(6,2),
	allergen_info TEXT,
	dietary_tags TEXT
);

CREATE TABLE IF NOT EXISTS public.meals (
	meal_id SERIAL PRIMARY KEY,
	user_id INT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
	meal_name VARCHAR(150) NOT NULL,
	total_calories INT,
	total_protein DECIMAL(6,2),
	total_carbs DECIMAL(6,2),
	total_fat DECIMAL(6,2),
	created_at TIMESTAMP NOT NULL DEFAULT NOW(),
	logged_at TIMESTAMP,
	best_dining_hall_location VARCHAR(255),
	meal_period VARCHAR(50) NOT NULL DEFAULT 'lunch'
);

ALTER TABLE public.meals
	ADD COLUMN IF NOT EXISTS best_dining_hall_location VARCHAR(255);

ALTER TABLE public.meals
	ADD COLUMN IF NOT EXISTS meal_period VARCHAR(50) NOT NULL DEFAULT 'lunch';

CREATE TABLE IF NOT EXISTS public.meal_items (
	meal_item_id SERIAL PRIMARY KEY,
	meal_id INT NOT NULL REFERENCES public.meals(meal_id) ON DELETE CASCADE,
	food_item_id INT NOT NULL REFERENCES public.food_items(food_item_id) ON DELETE RESTRICT,
	quantity INT NOT NULL DEFAULT 1
);

CREATE INDEX IF NOT EXISTS idx_meal_items_meal_food
	ON public.meal_items (meal_id, food_item_id);

CREATE TABLE IF NOT EXISTS public.user_preferences (
	preference_id SERIAL PRIMARY KEY,
	user_id INT NOT NULL UNIQUE REFERENCES public.users(user_id) ON DELETE CASCADE,
	dietary_restrictions TEXT,
	allergies TEXT,
	calorie_goal INT,
	protein_goal INT,
	favorite_dining_hall_id INT REFERENCES public.dining_halls(dining_hall_id)
);

CREATE TABLE IF NOT EXISTS public.menu_availability (
	availability_id SERIAL PRIMARY KEY,
	dining_hall_id INT NOT NULL REFERENCES public.dining_halls(dining_hall_id) ON DELETE CASCADE,
	food_item_id INT NOT NULL REFERENCES public.food_items(food_item_id) ON DELETE CASCADE,
	available_date DATE NOT NULL,
	meal_period VARCHAR(50) NOT NULL,
	is_available BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE INDEX IF NOT EXISTS idx_menu_availability_best_hall
	ON public.menu_availability (available_date, food_item_id, dining_hall_id)
	WHERE is_available = TRUE;

CREATE INDEX IF NOT EXISTS idx_menu_availability_menu_lookup
	ON public.menu_availability (available_date, meal_period, dining_hall_id, food_item_id)
	WHERE is_available = TRUE;

INSERT INTO public.users (first_name, last_name, email, role, created_at)
VALUES
	('admin', 'admin', 'admin@mail.com', 'admin', NOW()),
	('user', 'user', 'user@email.com', 'user', NOW())
ON CONFLICT (email) DO NOTHING;

INSERT INTO public.dining_halls (name, location)
SELECT seed.name, seed.location
FROM (VALUES
	('MarketPointe', 'Corbett Dr.'),
	('On The Green', '2911 Scioto Ln'),
	('Center Court', 'Campus Recreation Center'),
	('Stadium View Cafe', '2600 W Clifton Ave'),
	('The 86 Coffee Bar', '290 CCM Blvd'),
	('Bearcats Social', '2600 Clifton Ave')
) AS seed(name, location)
WHERE NOT EXISTS (
	SELECT 1
	FROM public.dining_halls AS existing
	WHERE existing.name = seed.name
);

INSERT INTO public.food_items (name, serving_size, calories, protein_g, carbs_g, fat_g, allergen_info, dietary_tags)
SELECT seed.name, seed.serving_size, seed.calories, seed.protein_g,
	seed.carbs_g, seed.fat_g, seed.allergen_info, seed.dietary_tags
FROM (VALUES
	('Roasted Garlic Chicken Penne Alfredo', '1 entree', 690, 49.0::DECIMAL(6,2), 77.0::DECIMAL(6,2), 21.0::DECIMAL(6,2), NULL, NULL),
	('Salmon, Barley and Lentil Salad', '1 salad', 422, 31.0::DECIMAL(6,2), 36.0::DECIMAL(6,2), 18.0::DECIMAL(6,2), NULL, NULL),
	('Cheese Pizza', '1 slice', 219, 10.0::DECIMAL(6,2), 28.0::DECIMAL(6,2), 7.0::DECIMAL(6,2), NULL, NULL),
	('Crunchy Carrot, Kale & Hummus Sandwich', '1 sandwich', 475, 14.0::DECIMAL(6,2), 71.0::DECIMAL(6,2), 15.0::DECIMAL(6,2), NULL, NULL),
	('Made to Order Omelet with Meat', '1 omelet', 284, 20.0::DECIMAL(6,2), 7.0::DECIMAL(6,2), 20.0::DECIMAL(6,2), NULL, NULL),
	('Scrambled Eggs', '1 serving', 189, 15.0::DECIMAL(6,2), 1.0::DECIMAL(6,2), 13.0::DECIMAL(6,2), NULL, NULL),
	('Scrambled Tofu', '1 serving', 97, 8.0::DECIMAL(6,2), 4.0::DECIMAL(6,2), 5.0::DECIMAL(6,2), NULL, NULL),
	('Hash Brown Patty', '1 patty', 164, 1.0::DECIMAL(6,2), 14.0::DECIMAL(6,2), 12.0::DECIMAL(6,2), NULL, NULL),
	('Brussels Sprouts & Citrus Salad', '1 serving', 57, 1.0::DECIMAL(6,2), 13.0::DECIMAL(6,2), 0.0::DECIMAL(6,2), NULL, NULL),
	('Oatmeal', '1 bowl', 116, 4.0::DECIMAL(6,2), 21.0::DECIMAL(6,2), 2.0::DECIMAL(6,2), NULL, NULL),
	('Chicken Soft Taco', '1 taco', 302, 18.0::DECIMAL(6,2), 35.0::DECIMAL(6,2), 11.0::DECIMAL(6,2), NULL, NULL),
	('Refried Bean Taco', '1 taco', 196, 10.0::DECIMAL(6,2), 33.0::DECIMAL(6,2), 3.0::DECIMAL(6,2), NULL, NULL),
	('Black Bean Burger', '1 burger', 259, 15.0::DECIMAL(6,2), 41.0::DECIMAL(6,2), 5.0::DECIMAL(6,2), NULL, NULL),
	('Grilled Garlic Chicken Sandwich', '1 sandwich', 299, 31.0::DECIMAL(6,2), 27.0::DECIMAL(6,2), 7.0::DECIMAL(6,2), NULL, NULL),
	('Pizza Slice (Variety)', '1 slice', 285, 12.0::DECIMAL(6,2), 36.0::DECIMAL(6,2), 10.0::DECIMAL(6,2), NULL, NULL),
	('Build-Your-Own Mexican-Style Rice Bowl', '1 bowl', 560, 25.0::DECIMAL(6,2), 78.0::DECIMAL(6,2), 16.0::DECIMAL(6,2), NULL, NULL),
	('Chicken Rice Bowl', '1 bowl', 510, 35.0::DECIMAL(6,2), 65.0::DECIMAL(6,2), 11.0::DECIMAL(6,2), NULL, NULL),
	('Vegetarian Rice Bowl', '1 bowl', 460, 16.0::DECIMAL(6,2), 75.0::DECIMAL(6,2), 10.0::DECIMAL(6,2), NULL, 'vegetarian'),
	('Espresso', '1 shot', 5, 0.0::DECIMAL(6,2), 1.0::DECIMAL(6,2), 0.0::DECIMAL(6,2), NULL, NULL),
	('Latte', '12 fl oz, whole milk', 190, 13.0::DECIMAL(6,2), 18.0::DECIMAL(6,2), 7.0::DECIMAL(6,2), 'Dairy', 'vegetarian'),
	('Iced Latte', '12 fl oz, whole milk', 190, 13.0::DECIMAL(6,2), 18.0::DECIMAL(6,2), 7.0::DECIMAL(6,2), 'Dairy', 'vegetarian'),
	('Cappuccino', '8 fl oz, whole milk', 80, 4.0::DECIMAL(6,2), 6.0::DECIMAL(6,2), 4.0::DECIMAL(6,2), 'Dairy', 'vegetarian'),
	('Cold Brew Coffee', '12 fl oz, black', 5, 0.0::DECIMAL(6,2), 1.0::DECIMAL(6,2), 0.0::DECIMAL(6,2), NULL, NULL),
	('Breakfast Burrito (BABB)', '1 burrito', 530, 24.0::DECIMAL(6,2), 55.0::DECIMAL(6,2), 24.0::DECIMAL(6,2), NULL, NULL),
	('Sushi Roll (Ibasho)', '1 roll', 300, 12.0::DECIMAL(6,2), 48.0::DECIMAL(6,2), 6.0::DECIMAL(6,2), NULL, NULL),
	('Korean-Inspired Bowl (Cincy Seoul)', '1 bowl', 620, 32.0::DECIMAL(6,2), 78.0::DECIMAL(6,2), 18.0::DECIMAL(6,2), NULL, NULL),
	('Vegetarian Breakfast Burrito', '1 burrito', 440, 16.0::DECIMAL(6,2), 58.0::DECIMAL(6,2), 15.0::DECIMAL(6,2), NULL, 'vegetarian'),
	('Salmon Sushi Roll', '1 roll', 320, 18.0::DECIMAL(6,2), 45.0::DECIMAL(6,2), 8.0::DECIMAL(6,2), NULL, NULL)
) AS seed(name, serving_size, calories, protein_g, carbs_g, fat_g, allergen_info, dietary_tags)
WHERE NOT EXISTS (
	SELECT 1
	FROM public.food_items AS existing
	WHERE existing.name = seed.name
);

INSERT INTO public.menu_availability (dining_hall_id, food_item_id, available_date, meal_period, is_available)
SELECT dining_hall.dining_hall_id, food_item.food_item_id, CURRENT_DATE, meal_periods.meal_period, TRUE
FROM (VALUES
	('MarketPointe', 'Roasted Garlic Chicken Penne Alfredo'),
	('MarketPointe', 'Salmon, Barley and Lentil Salad'),
	('MarketPointe', 'Cheese Pizza'),
	('MarketPointe', 'Crunchy Carrot, Kale & Hummus Sandwich'),
	('MarketPointe', 'Made to Order Omelet with Meat'),
	('On The Green', 'Scrambled Eggs'),
	('On The Green', 'Scrambled Tofu'),
	('On The Green', 'Hash Brown Patty'),
	('On The Green', 'Brussels Sprouts & Citrus Salad'),
	('On The Green', 'Oatmeal'),
	('Center Court', 'Chicken Soft Taco'),
	('Center Court', 'Refried Bean Taco'),
	('Center Court', 'Black Bean Burger'),
	('Center Court', 'Grilled Garlic Chicken Sandwich'),
	('Center Court', 'Cheese Pizza'),
	('Stadium View Cafe', 'Pizza Slice (Variety)'),
	('Stadium View Cafe', 'Build-Your-Own Mexican-Style Rice Bowl'),
	('Stadium View Cafe', 'Cheese Pizza'),
	('Stadium View Cafe', 'Chicken Rice Bowl'),
	('Stadium View Cafe', 'Vegetarian Rice Bowl'),
	('The 86 Coffee Bar', 'Espresso'),
	('The 86 Coffee Bar', 'Latte'),
	('The 86 Coffee Bar', 'Iced Latte'),
	('The 86 Coffee Bar', 'Cappuccino'),
	('The 86 Coffee Bar', 'Cold Brew Coffee'),
	('Bearcats Social', 'Breakfast Burrito (BABB)'),
	('Bearcats Social', 'Sushi Roll (Ibasho)'),
	('Bearcats Social', 'Korean-Inspired Bowl (Cincy Seoul)'),
	('Bearcats Social', 'Vegetarian Breakfast Burrito'),
	('Bearcats Social', 'Salmon Sushi Roll')
) AS seed(dining_hall_name, food_item_name)
CROSS JOIN (VALUES ('lunch'), ('dinner')) AS meal_periods(meal_period)
JOIN public.dining_halls AS dining_hall
	ON dining_hall.name = seed.dining_hall_name
JOIN public.food_items AS food_item
	ON food_item.name = seed.food_item_name
WHERE NOT EXISTS (
	SELECT 1
	FROM public.menu_availability AS existing
	WHERE existing.dining_hall_id = dining_hall.dining_hall_id
		AND existing.food_item_id = food_item.food_item_id
		AND existing.available_date = CURRENT_DATE
		AND existing.meal_period = meal_periods.meal_period
);

DELETE FROM public.menu_availability AS availability
USING public.dining_halls AS dining_hall
WHERE availability.dining_hall_id = dining_hall.dining_hall_id
	AND availability.meal_period = 'all-day'
	AND dining_hall.name IN (
		'MarketPointe', 'On The Green', 'Center Court', 'Stadium View Cafe',
		'The 86 Coffee Bar', 'Bearcats Social'
	);

WITH hall_scores AS (
	SELECT meal.meal_id,
		dining_hall.dining_hall_id,
		dining_hall.name AS dining_hall_name,
		COALESCE(dining_hall.location, dining_hall.name) AS location,
		COUNT(DISTINCT meal_item.food_item_id)
			FILTER (WHERE availability.availability_id IS NOT NULL) AS available_item_count,
		COUNT(DISTINCT meal_item.food_item_id) AS total_item_count
	FROM public.meals AS meal
	JOIN public.meal_items AS meal_item ON meal_item.meal_id = meal.meal_id
	CROSS JOIN public.dining_halls AS dining_hall
	LEFT JOIN public.menu_availability AS availability
		ON availability.dining_hall_id = dining_hall.dining_hall_id
		AND availability.food_item_id = meal_item.food_item_id
		AND availability.available_date = meal.created_at::date
		AND availability.meal_period = meal.meal_period
		AND availability.is_available = TRUE
	GROUP BY meal.meal_id, dining_hall.dining_hall_id
), best_halls AS (
	SELECT DISTINCT ON (meal_id) meal_id, location
	FROM hall_scores
	WHERE available_item_count > 0
	ORDER BY meal_id,
		available_item_count::numeric / NULLIF(total_item_count, 0) DESC,
		available_item_count DESC,
		dining_hall_name, dining_hall_id
)
UPDATE public.meals AS meal
SET best_dining_hall_location = best_hall.location
FROM best_halls AS best_hall
WHERE meal.meal_id = best_hall.meal_id;

UPDATE public.meals AS meal
SET best_dining_hall_location = NULL
WHERE NOT EXISTS (
	SELECT 1
	FROM public.menu_availability AS availability
	JOIN public.meal_items AS meal_item
		ON meal_item.food_item_id = availability.food_item_id
	WHERE meal_item.meal_id = meal.meal_id
		AND availability.available_date = meal.created_at::date
		AND availability.meal_period = meal.meal_period
		AND availability.is_available = TRUE
);
