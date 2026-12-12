-- FOOD-104 Добавление блюда
BEGIN;
CREATE OR REPLACE FUNCTION vizgaleva_food.add_product(
    p_product_name        varchar,
    p_product_category_id uuid,
    p_price               numeric,
    p_restaurant_id       uuid,
    p_status              vizgaleva_food.product_status,
    p_description         text,
    p_photo_url           text DEFAULT NULL   
)
RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE
    v_constraint  text;
    v_product_id  uuid;
BEGIN
    INSERT INTO vizgaleva_food.product
        (product_id, product_name, product_category_id, price, restaurant_id,
         photo_url, rating, status, description)
    VALUES (exts.uuid_generate_v4(), p_product_name, p_product_category_id, p_price, p_restaurant_id,
            p_photo_url, NULL, p_status, p_description)                  
    RETURNING product_id INTO v_product_id;

    RETURN v_product_id;


EXCEPTION
    WHEN check_violation OR foreign_key_violation THEN
        GET STACKED DIAGNOSTICS v_constraint = CONSTRAINT_NAME;
        RAISE EXCEPTION '%',
            CASE v_constraint
                WHEN 'product_price_positive_check'     THEN format('Цена блюда не может быть отрицательной или нулевой: %s (BR-5.3)', p_price)
                WHEN 'product_photo_url_check'          THEN format('Фото должно быть ссылкой, начинающейся с http:// или https://: %s (BR-5.6)', p_photo_url)
                WHEN 'product_restaurant_id_fkey'       THEN format('Ресторан с restaurant_id = %s не существует', p_restaurant_id)
                WHEN 'product_product_category_id_fkey'  THEN format('Категория с product_category_id = %s не существует', p_product_category_id)
                ELSE SQLERRM
            END
            USING ERRCODE = SQLSTATE;
END;
$$;

COMMIT;
