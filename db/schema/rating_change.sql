-- FOOD-105 Триггер пересчёта рейтинга

BEGIN;


CREATE OR REPLACE FUNCTION vizgaleva_food.rating_change() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_entity_type vizgaleva_food.review_entity_type;
    v_entity_id   uuid;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_entity_type := OLD.entity_type;
        v_entity_id   := OLD.entity_id;
    ELSE
        v_entity_type := NEW.entity_type;
        v_entity_id   := NEW.entity_id;
    END IF;

    IF v_entity_type = 'блюдо' THEN
        UPDATE vizgaleva_food.product
           SET rating = (SELECT round(avg(r.rating), 1)
                           FROM vizgaleva_food.review r
                          WHERE r.entity_type = 'блюдо'
                            AND r.entity_id = v_entity_id)
         WHERE product_id = v_entity_id;
    ELSIF v_entity_type = 'ресторан' THEN
        UPDATE vizgaleva_food.restaurant
           SET rating = (SELECT round(avg(r.rating), 2)
                           FROM vizgaleva_food.review r
                          WHERE r.entity_type = 'ресторан'
                            AND r.entity_id = v_entity_id)
         WHERE restaurant_id = v_entity_id;
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS rating_change ON vizgaleva_food.review;
CREATE TRIGGER rating_change
    AFTER INSERT OR DELETE OR UPDATE OF rating
    ON vizgaleva_food.review
    FOR EACH ROW
    EXECUTE FUNCTION vizgaleva_food.rating_change();

-- Ускоряет вычисление AVG по конкретной сущности; 
CREATE INDEX IF NOT EXISTS review_entity_rating_idx
    ON vizgaleva_food.review (entity_type, entity_id)
    INCLUDE (rating);

COMMIT;
