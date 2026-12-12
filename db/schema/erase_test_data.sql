-- FOOD-103 Удаление тестовых данных

BEGIN;

CREATE OR REPLACE PROCEDURE vizgaleva_food.erase_test_data()
LANGUAGE plpgsql AS $$
BEGIN
    -- 1. отзывы: ссылаются на client, order и order_structure
    DELETE FROM vizgaleva_food.review;

    -- 2. оплаты: ссылаются на order (в том числе по сумме)
    --    триггер payment_update_order_pay_status при этом пересчитает pay_status у заказов,
    --    это не мешает, заказы все равно удаляются следующим шагом
    DELETE FROM vizgaleva_food.payment;

    -- 3 позиции заказов: ссылаются на order и product
    DELETE FROM vizgaleva_food.order_structure;

    -- 4 выплаты курьерам: ссылаются на courier
    DELETE FROM vizgaleva_food.courier_pay;

    -- 5. заказы: ссылаются на courier, client, address, restaurant и client_address
    DELETE FROM vizgaleva_food."order";

    -- 6. привязки адресов к клиентам: ссылаются на client и address
    DELETE FROM vizgaleva_food.client_address;

    -- 7. блюда: ссылаются на restaurant и product_category
    DELETE FROM vizgaleva_food.product;

    -- 8. категории блюд: больше никто не ссылается
    DELETE FROM vizgaleva_food.product_category;

    -- 9. рестораны: ссылаются на address и company_details
    DELETE FROM vizgaleva_food.restaurant;

    -- 9a. реквизиты ресторанов: больше никто не ссылается (UNIQUE у restaurant.company_details_id)
    DELETE FROM vizgaleva_food.company_details;
    -- 10. справочники без внешних ключей, на них уже никто не ссылается
    DELETE FROM vizgaleva_food.address;
    DELETE FROM vizgaleva_food.client;
    DELETE FROM vizgaleva_food.courier;
END;
$$;

COMMIT;
