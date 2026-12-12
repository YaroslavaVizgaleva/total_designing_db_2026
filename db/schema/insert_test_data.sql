-- FOOD-102. Генератор тестовых данных

CREATE OR REPLACE PROCEDURE vizgaleva_food.insert_test_data(p_value integer)
LANGUAGE plpgsql
AS $procedure$
DECLARE
    v_clients               uuid[];
    v_restaurant_addresses  uuid[];
    v_client_addresses      uuid[];
    v_company_details       uuid[];
    v_restaurants           uuid[];
    v_active_couriers       uuid[];
    v_categories            uuid[];
    v_products              uuid[];
    v_product_prices        numeric[];
    v_orders                uuid[];
    v_delivery_clients      uuid[] := '{}';
    v_delivery_addresses    uuid[] := '{}';
    v_address_pool          uuid[];
    v_selected_address      uuid;
    v_order_products        uuid[];
    v_selected_product      uuid;
    v_price                 numeric(7,2);
    v_selected              uuid[] := '{}';
    v_qtys                  integer[] := '{}';
    v_total                 numeric;
    v_max_price             numeric(7,2);
    v_max_idx               integer;
    v_restaurant_statuses   vizgaleva_food.restaurant_status[];
    v_courier_statuses      vizgaleva_food.courier_status[];
    v_product_statuses      vizgaleva_food.product_status[];
    v_order_statuses        vizgaleva_food.order_status[];
    v_order_pay_statuses    vizgaleva_food.order_pay_status[];
    v_payment_types         vizgaleva_food.payment_type[];
    v_payment_statuses      vizgaleva_food.payment_status[];
    v_review_entity_types   vizgaleva_food.review_entity_type[];
    v_active_courier_statuses vizgaleva_food.courier_status[];
    v_now                   timestamp;
    v_period_start          timestamp;
    v_first_pay_month       date;
    v_last_phone            bigint;
    v_last_login            bigint;
    v_last_inn              bigint;
    v_last_ogrn             bigint;
    v_last_bank_account     numeric;
    v_last_cour_phone       bigint;
    v_category_offset       bigint;
    v_i                     integer;
    v_j                     integer;
    v_address_count         integer;
    v_address_index         integer;
    v_restaurant_index      integer;
    v_product_count         integer;
    v_product_index         integer;
BEGIN
    IF p_value IS NULL OR p_value <= 0 THEN
        RAISE EXCEPTION
            'insert_test_data: value должен быть положительным целым числом';
    END IF;

    v_now := localtimestamp;
    v_period_start := v_now - interval '180 days';
    v_first_pay_month :=
        (date_trunc('month', current_date) - interval '5 months')::date;
    -- Все значения enum берутся через enum_range(). Индекс 1 + floor(...)
    -- находится в диапазоне 1..N даже при random() = 0.
    v_restaurant_statuses :=
        enum_range(NULL::vizgaleva_food.restaurant_status);
    v_courier_statuses :=
        enum_range(NULL::vizgaleva_food.courier_status);
    v_active_courier_statuses :=
        array_remove(v_courier_statuses,
                     'уволен'::vizgaleva_food.courier_status);
    v_product_statuses :=
        enum_range(NULL::vizgaleva_food.product_status);
    v_order_statuses :=
        enum_range(NULL::vizgaleva_food.order_status);
    v_order_pay_statuses :=
        enum_range(NULL::vizgaleva_food.order_pay_status);
    v_payment_types :=
        enum_range(NULL::vizgaleva_food.payment_type);
    v_payment_statuses :=
        enum_range(NULL::vizgaleva_food.payment_status);
    v_review_entity_types :=
        enum_range(NULL::vizgaleva_food.review_entity_type);

    /* ===================================================================
       1. Категории блюд: value строк (справочник без FK)

       ====================================================================== */

    SELECT count(*)
    INTO v_category_offset
    FROM vizgaleva_food.product_category;

    WITH ins AS (
        INSERT INTO vizgaleva_food.product_category (
            product_category_id,
            product_category_name
        )
        SELECT
            s.id,
                  left(
                       repeat(
                           substring(
                               'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                               1 + floor(random() * 33)::int,
                               1 + floor(random() * 3)::int
                           ),
                           1 + floor(random() * 30)::int
                       ),
                       90
                   )
                || '_' || (v_category_offset + s.g)::text
        FROM (
            SELECT s.g, exts.uuid_generate_v4() AS id
            FROM generate_series(1, p_value) AS s(g)
        ) AS s
        RETURNING product_category_id
    )
    SELECT array_agg(i.product_category_id)
    INTO v_categories
    FROM ins AS i;

    /* =====================================================================
       2. Курьеры: value строк (справочник без FK)

        ====================================================================== */

    SELECT COALESCE(
               max(substring(phone_number from 3)::bigint),
               8000000000
           )
    INTO v_last_cour_phone
    FROM vizgaleva_food.courier
    WHERE phone_number ~ '^[+]7[0-9]{10}$';

    IF v_last_cour_phone + p_value > 9999999999 THEN
        RAISE EXCEPTION
            'insert_test_data: исчерпан диапазон тестовых телефонов курьеров';
    END IF;

    WITH src AS (
        SELECT
            s.g,
            exts.uuid_generate_v4() AS id,
            current_date - floor(random() * 181)::int AS hire_dt,
            CASE
                WHEN s.g = 1 THEN
                    v_active_courier_statuses[
                        1 + floor(
                            random()
                            * cardinality(v_active_courier_statuses)
                        )::int
                    ]
                ELSE v_courier_statuses[
                    1 + floor(
                        random() * cardinality(v_courier_statuses)
                    )::int
                ]
            END AS st
        FROM generate_series(1, p_value) AS s(g)
    ),
    ins AS (
        INSERT INTO vizgaleva_food.courier (
            courier_id,
            name,
            last_name,
            family,
            phone_number,
            status,
            hire_date,
            dismissal_date,
            coefficient
        )
        SELECT
            s.id,
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 7)::int
                ),
                20
            ),
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 7)::int
                ),
                20
            ),
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 17)::int
                ),
                50
            ),
            '+7' || lpad((v_last_cour_phone + s.g)::text, 10, '0'),
            s.st,
            s.hire_dt,
            CASE
                WHEN s.st
                     = 'уволен'::vizgaleva_food.courier_status THEN
                    s.hire_dt
                    + floor(
                        random() * (current_date - s.hire_dt + 1)
                    )::int
                ELSE NULL
            END,
            0.1
        FROM src AS s
        RETURNING courier_id, status
    )
    SELECT array_agg(i.courier_id)
    INTO v_active_couriers
    FROM ins AS i
    WHERE i.status <> 'уволен'::vizgaleva_food.courier_status;

    /* ==================================================================
       3. Адреса: value * 5 строк (справочник без FK)

      ==================================================================== */

    -- 3a. Адреса ресторанов: value строк.
    WITH ins AS (
        INSERT INTO vizgaleva_food.address (
            address_id,
            street,
            house_number,
            apartment_office
        )
        SELECT
            s.id,
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 23)::int
                ),
                67
            ) || '_' || replace(s.id::text, '-', ''),
            (1 + floor(random() * 200)::int)::text,
            (1 + floor(random() * 300)::int)::text
        FROM (
            SELECT exts.uuid_generate_v4() AS id
            FROM generate_series(1, p_value)
        ) AS s
        RETURNING address_id
    )
    SELECT array_agg(i.address_id)
    INTO v_restaurant_addresses
    FROM ins AS i;

    -- 3b. Адреса клиентов: value * 4 строки.
    WITH ins AS (
        INSERT INTO vizgaleva_food.address (
            address_id,
            street,
            house_number,
            apartment_office
        )
        SELECT
            s.id,
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 23)::int
                ),
                67
            ) || '_' || replace(s.id::text, '-', ''),
            (1 + floor(random() * 200)::int)::text,
            CASE
                WHEN random() < 0.20 THEN NULL
                ELSE (1 + floor(random() * 300)::int)::text
            END
        FROM (
            SELECT exts.uuid_generate_v4() AS id
            FROM generate_series(1, p_value * 4)
        ) AS s
        RETURNING address_id
    )
    SELECT array_agg(i.address_id)
    INTO v_client_addresses
    FROM ins AS i;

    /* ======================================================================
       4. Реквизиты: value строк (дополнительный справочник ресторанов)
       ====================================================================== */

    SELECT
        COALESCE(
            max(inn::bigint) FILTER (WHERE inn ~ '^[0-9]{12}$'),
            100000000000
        ),
        COALESCE(
            max(ogrn::bigint) FILTER (WHERE ogrn ~ '^[0-9]{15}$'),
            100000000000000
        ),
        COALESCE(
            max(bank_account::numeric)
                FILTER (WHERE bank_account ~ '^[0-9]{20}$'),
            10000000000000000000
        )
    INTO v_last_inn, v_last_ogrn, v_last_bank_account
    FROM vizgaleva_food.company_details;

    IF v_last_inn + p_value > 999999999999
       OR v_last_ogrn + p_value > 999999999999999
       OR v_last_bank_account + p_value > 99999999999999999999 THEN
        RAISE EXCEPTION
            'insert_test_data: исчерпан диапазон тестовых реквизитов';
    END IF;

    WITH src AS (
        SELECT s.g, exts.uuid_generate_v4() AS id
        FROM generate_series(1, p_value) AS s(g)
    ),
    ins AS (
        INSERT INTO vizgaleva_food.company_details (
            company_details_id,
            inn,
            ogrn,
            bank_account
        )
        SELECT
            s.id,
            lpad((v_last_inn + s.g)::text, 12, '0'),
            lpad((v_last_ogrn + s.g)::text, 15, '0'),
            lpad((v_last_bank_account + s.g)::text, 20, '0')
        FROM src AS s
        RETURNING company_details_id
    )
    SELECT array_agg(i.company_details_id)
    INTO v_company_details
    FROM ins AS i;

    /* ===================================================================
       5. Рестораны: value строк 
       ==================================================================== */

    WITH src AS (
        SELECT s.g, exts.uuid_generate_v4() AS id
        FROM generate_series(1, p_value) AS s(g)
    ),
    ins AS (
        INSERT INTO vizgaleva_food.restaurant (
            restaurant_id,
            restaurant_name,
            address_id,
            company_details_id,
            description,
            work_start,
            work_end,
            status
        )
        SELECT
            s.id,
            'Ресторан_'
                || left(
                       repeat(
                           substring(
                               'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                               1 + floor(random() * 33)::int,
                               1 + floor(random() * 3)::int
                           ),
                           1 + floor(random() * 34)::int
                       ),
                       100
                   ),
            v_restaurant_addresses[s.g],
            v_company_details[s.g],
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 34)::int
                ),
                100
            ),
            time '08:00' + (s.g % 4) * interval '1 hour',
            time '20:00' + (s.g % 3) * interval '1 hour',
            v_restaurant_statuses[
                1 + floor(
                    random() * cardinality(v_restaurant_statuses)
                )::int
            ]
        FROM src AS s
    )
    SELECT array_agg(id ORDER BY g)
    INTO v_restaurants
    FROM src;

    /* ===================================================================
       6. Клиенты: value строк 
       ===================================================================== */

    SELECT COALESCE(
               max(substring(phone_number FROM '^\+7([0-9]{10})$')::bigint),
               1000000000
           )
    INTO v_last_phone
    FROM vizgaleva_food.client;
    SELECT COALESCE(
               max(substring(login FROM '_([0-9]+)$')::bigint),
               0
           )
    INTO v_last_login
    FROM vizgaleva_food.client;

    IF v_last_phone + p_value > 9999999999 THEN
        RAISE EXCEPTION
            'insert_test_data: исчерпан диапазон тестовых телефонов';
    END IF;

    WITH src AS (
        SELECT s.g, exts.uuid_generate_v4() AS id
        FROM generate_series(1, p_value) AS s(g)
    ),
    ins AS (
        INSERT INTO vizgaleva_food.client (
            client_id,
            login,
            password,
            phone_number
        )
        SELECT
            s.id,
            left(
                'u_'
                    || repeat(
                        substring(
                            'abcdefghijklmnopqrstuvwxyz_',
                            1 + floor(random() * 27)::int,
                            1 + floor(random() * 3)::int
                        ),
                        1 + floor(random() * 12)::int
                    )
                    || '_' || (v_last_login + s.g)::text,
                50
            ),
            md5(random()::text),
            '+7' || lpad((v_last_phone + s.g)::text, 10, '0')
        FROM src AS s
    )
    SELECT array_agg(id ORDER BY g)
    INTO v_clients
    FROM src;

    /* =====================================================================
       7. client_address: у каждого клиента 1..3 уникальных адреса
       ====================================================================== */

    FOR v_i IN 1..cardinality(v_clients) LOOP
        v_address_pool := v_client_addresses;
        v_address_count := 1 + floor(random() * 3)::int;

        FOR v_j IN 1..v_address_count LOOP
            v_address_index :=
                1 + floor(random() * cardinality(v_address_pool))::int;
            v_selected_address := v_address_pool[v_address_index];

            INSERT INTO vizgaleva_food.client_address (
                client_id,
                address_id
            )
            VALUES (v_clients[v_i], v_selected_address);

            v_delivery_clients :=
                array_append(v_delivery_clients, v_clients[v_i]);
            v_delivery_addresses :=
                array_append(v_delivery_addresses, v_selected_address);
            v_address_pool :=
                array_remove(v_address_pool, v_selected_address);
        END LOOP;
    END LOOP;

    /* ===================================================================
       8. Блюда: value * 5 строк, ровно пять блюд на ресторан
       ===================================================================== */

    WITH src AS (
        SELECT
            s.g,
            exts.uuid_generate_v4() AS id,
            round((100 + random() * 5000)::numeric, 2) AS price
        FROM generate_series(1, p_value * 5) AS s(g)
    ),
    ins AS (
        INSERT INTO vizgaleva_food.product (
            product_id,
            product_name,
            product_category_id,
            price,
            restaurant_id,
            photo_url,
            status,
            description
        )
        SELECT
            s.id,
            'Блюдо_'
                || left(
                       repeat(
                           substring(
                               'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                               1 + floor(random() * 33)::int,
                               1 + floor(random() * 3)::int
                           ),
                           1 + floor(random() * 34)::int
                       ),
                       100
                   ),
            v_categories[1 + floor(random() * cardinality(v_categories))::int],
            s.price,
            v_restaurants[(s.g - 1) / 5 + 1],
            CASE
                WHEN random() < 0.25 THEN NULL
                ELSE 'https://cdn.foodexpress.ru/products/'
                     || s.id::text || '.jpg'
            END,
            v_product_statuses[
                1 + floor(
                    random() * cardinality(v_product_statuses)
                )::int
            ],
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 34)::int
                ),
                100
            )
        FROM src AS s
    )
    SELECT
        array_agg(id ORDER BY g),
        array_agg(price ORDER BY g)
    INTO v_products, v_product_prices
    FROM src;

    /* ====================================================================
       9. Заказы: value * 5 строк
       ===================================================================== */

    WITH src AS (
        SELECT s.g, exts.uuid_generate_v4() AS id
        FROM generate_series(1, p_value * 5) AS s(g)
    ),
    t1 AS (
        SELECT
            s.*,
            1 + floor(
                random() * cardinality(v_delivery_clients)
            )::int AS client_address_idx
        FROM src AS s
    ),
    t2 AS (
        SELECT
            p.g,
            p.id,
            v_active_couriers[
                (p.g - 1) % cardinality(v_active_couriers) + 1
            ] AS courier_id,
            v_delivery_clients[p.client_address_idx] AS client_id,
            v_delivery_addresses[p.client_address_idx] AS address_id,
            v_restaurants[(p.g - 1) % p_value + 1] AS restaurant_id,
            CASE
                WHEN p.g <= 3 * p_value THEN
                    'доставлен'::vizgaleva_food.order_status
                ELSE v_order_statuses[
                    1 + floor(
                        random() * cardinality(v_order_statuses)
                    )::int
                ]
            END AS order_status
        FROM t1 AS p
    ),
    t3 AS (
        SELECT
            p.*,
            GREATEST(v_period_start, c.hire_date::timestamp) AS base_ts
        FROM t2 AS p
        JOIN vizgaleva_food.courier AS c
          ON c.courier_id = p.courier_id
    ),
    t4 AS (
        SELECT
            j.*,
            j.base_ts + random() * (v_now - j.base_ts) AS order_ts
        FROM t3 AS j
    ),
    ins AS (
        INSERT INTO vizgaleva_food."order" (
            order_id,
            courier_id,
            client_id,
            address_id,
            restaurant_id,
            order_timestamp,
            delivery_timestamp,
            order_amount,
            status,
            pay_status,
            description
        )
        SELECT
            s.id,
            s.courier_id,
            s.client_id,
            s.address_id,
            s.restaurant_id,
            s.order_ts,
            CASE
                WHEN s.order_status
                     = 'доставлен'::vizgaleva_food.order_status THEN
                    s.order_ts + random() * (v_now - s.order_ts)
                ELSE NULL
            END,
            1000.00, -- ниже заменяется итоговой суммой позиций заказа
            s.order_status,
            'ожидает'::vizgaleva_food.order_pay_status,
            left(
                repeat(
                    substring(
                        'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                        1 + floor(random() * 33)::int,
                        1 + floor(random() * 3)::int
                    ),
                    1 + floor(random() * 34)::int
                ),
                100
            )
        FROM t4 AS s
    )
    SELECT array_agg(id ORDER BY g)
    INTO v_orders
    FROM src;

    /* =====================================================================
       10. order_structure: 1..5 уникальных блюд из ресторана заказа
       ====================================================================== */

    FOR v_i IN 1..cardinality(v_orders) LOOP

        v_restaurant_index := (v_i - 1) % p_value + 1;
        v_order_products := v_products[
            (v_restaurant_index - 1) * 5 + 1
            : v_restaurant_index * 5
        ];

        v_product_count := 1 + floor(
            random() * least(5, cardinality(v_order_products))
        )::int;

        v_selected := '{}';
        v_qtys := '{}';
        v_total := 0;
        v_max_price := 0;
        v_max_idx := 0;

        FOR v_j IN 1..v_product_count LOOP
            v_product_index := 1 + floor(
                random() * cardinality(v_order_products)
            )::int;
            v_selected_product := v_order_products[v_product_index];
            v_price := v_product_prices[
                array_position(v_products, v_selected_product)
            ];

            v_qtys[v_j] := 1 + floor(
                random() * least(5, floor(90909.08 / 5 / v_price))::int
            )::int;
            v_selected[v_j] := v_selected_product;
            v_total := v_total + v_price * v_qtys[v_j];

            IF v_price > v_max_price THEN
                v_max_price := v_price;
                v_max_idx := v_j;
            END IF;

            v_order_products :=
                array_remove(v_order_products, v_selected_product);
        END LOOP;

        IF v_total < 909.09 THEN
            v_qtys[v_max_idx] := v_qtys[v_max_idx]
                + ceil((909.09 - v_total) / v_max_price)::int;
        END IF;

        FOR v_j IN 1..v_product_count LOOP
            INSERT INTO vizgaleva_food.order_structure (
                order_id,
                product_id,
                quantity
            )
            VALUES (
                v_orders[v_i],
                v_selected[v_j],
                v_qtys[v_j]
            );
        END LOOP;
    END LOOP;

    -- Стоимость заказа фиксируется до оплат: payment.amount ссылается
    -- составным FK на (order_id, total_amount).
    UPDATE vizgaleva_food."order" AS o
    SET order_amount = x.order_amount
    FROM (
        SELECT
            os.order_id,
            round(sum(p.price * os.quantity), 2) AS order_amount
        FROM vizgaleva_food.order_structure AS os
        JOIN vizgaleva_food.product AS p
          ON p.product_id = os.product_id
        WHERE os.order_id = ANY (v_orders)
        GROUP BY os.order_id
    ) AS x
    WHERE o.order_id = x.order_id;

    /* ======================================================================
       11. Оплаты: value * 5 строк, ровно одна успешная на каждый заказ


       ==================================================================== */

    WITH src AS (
        SELECT
            v_payment_types[
                1 + (s.g - 1) % cardinality(v_payment_types)
            ] AS pay_type,
            o.order_id,
            o.total_amount,
            o.order_timestamp
        FROM generate_series(1, p_value * 5) AS s(g)
        JOIN vizgaleva_food."order" AS o
          ON o.order_id = v_orders[s.g]
    )
    INSERT INTO vizgaleva_food.payment (
        order_id,
        payment_type,
        amount,
        transaction_id,
        transaction_timestamp,
        status
    )
    SELECT
        s.order_id,
        s.pay_type,
        s.total_amount,
        CASE
            WHEN s.pay_type = 'наличные'::vizgaleva_food.payment_type
                THEN NULL
            ELSE lpad((floor(random() * 1e10))::bigint::text, 10, '0')
                 || lpad((floor(random() * 1e10))::bigint::text, 10, '0')
        END,
        s.order_timestamp
            + random() * (v_now - s.order_timestamp),
        'успех'::vizgaleva_food.payment_status
    FROM src AS s;

    /* =====================================================================
       12. Отзывы: value * 5 строк, по одному на заказ
       ====================================================================== */

    WITH src AS (
        SELECT
            s.g,
            exts.uuid_generate_v4() AS id,
            o.order_id,
            o.client_id,
            o.restaurant_id,
            COALESCE(o.delivery_timestamp, o.order_timestamp) AS base_ts,
            v_review_entity_types[
                1 + (s.g - 1) % cardinality(v_review_entity_types)
            ] AS e_type
        FROM generate_series(1, p_value * 5) AS s(g)
        JOIN vizgaleva_food."order" AS o
          ON o.order_id = v_orders[s.g]
    )
    INSERT INTO vizgaleva_food.review (
        review_id,
        client_id,
        review_timestamp,
        entity_id,
        entity_type,
        order_id,
        description,
        photo_url,
        rating
    )
    SELECT
        s.id,
        s.client_id,
        s.base_ts + random() * (v_now - s.base_ts),
        CASE s.e_type
            WHEN 'блюдо'::vizgaleva_food.review_entity_type THEN (
                SELECT os.product_id
                FROM vizgaleva_food.order_structure AS os
                WHERE os.order_id = s.order_id
                LIMIT 1
            )
            WHEN 'ресторан'::vizgaleva_food.review_entity_type
                THEN s.restaurant_id
            ELSE s.order_id
        END,
        s.e_type,
        s.order_id,
        left(
            repeat(
                substring(
                    'абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
                    1 + floor(random() * 33)::int,
                    1 + floor(random() * 3)::int
                ),
                1 + floor(random() * 34)::int
            ),
            100
        ),
        CASE
            WHEN random() < 0.30 THEN NULL
            ELSE 'https://cdn.foodexpress.ru/reviews/'
                 || s.id::text || '.jpg'
        END,
        (1 + floor(random() * 5))::numeric(2,1)
    FROM src AS s;

    /* =====================================================================
       13. Рейтинги
       ====================================================================== */

    UPDATE vizgaleva_food.product AS p
    SET rating = x.new_rating
    FROM (
        SELECT
            r.entity_id,
            round(avg(r.rating), 1) AS new_rating
        FROM vizgaleva_food.review AS r
        WHERE r.entity_type = 'блюдо'::vizgaleva_food.review_entity_type
          AND r.entity_id = ANY (v_products)
        GROUP BY r.entity_id
    ) AS x
    WHERE p.product_id = x.entity_id;

    UPDATE vizgaleva_food.restaurant AS r
    SET rating = x.new_rating
    FROM (
        SELECT
            rv.entity_id,
            round(avg(rv.rating), 2) AS new_rating
        FROM vizgaleva_food.review AS rv
        WHERE rv.entity_type = 'ресторан'::vizgaleva_food.review_entity_type
          AND rv.entity_id = ANY (v_restaurants)
        GROUP BY rv.entity_id
    ) AS x
    WHERE r.restaurant_id = x.entity_id;

    /* =====================================================================
       14. Выплаты курьерам за шесть месяцев

       ====================================================================== */

    WITH
    months AS (
        SELECT
            gs AS seq,
            (v_first_pay_month + gs * interval '1 month')::date
                AS month_start
        FROM generate_series(0, 5) AS gs
    ),
    order_stats AS (
        SELECT
            o.courier_id,
            date_trunc('month', o.delivery_timestamp)::date AS month_start,
            count(*) AS deliveries,
            sum(o.commission) AS commission_sum
        FROM vizgaleva_food."order" AS o
        WHERE o.status = 'доставлен'::vizgaleva_food.order_status
          AND o.delivery_timestamp >= v_first_pay_month::timestamp
          AND o.delivery_timestamp < (
                date_trunc('month', current_date)
                + interval '1 month'
              )::timestamp
        GROUP BY
            o.courier_id,
            date_trunc('month', o.delivery_timestamp)::date
    ),
    stats AS (
        SELECT
            c.courier_id,
            m.seq,
            m.month_start,
            COALESCE(os.deliveries, 0) AS deliveries,
            COALESCE(os.commission_sum, 0::numeric) AS commission_sum,
            CASE
                WHEN COALESCE(os.deliveries, 0) > 500 THEN 0.5
                WHEN COALESCE(os.deliveries, 0) > 250 THEN 0.3
                WHEN COALESCE(os.deliveries, 0) > 150 THEN 0.2
                ELSE 0.1
            END::numeric(2,1) AS coefficient
        FROM vizgaleva_food.courier AS c
        CROSS JOIN months AS m
        LEFT JOIN order_stats AS os
          ON os.courier_id = c.courier_id
         AND os.month_start = m.month_start
    ),
    calc AS (
        SELECT
            s.courier_id,
            s.seq,
            s.month_start,
            s.commission_sum,
            s.coefficient AS next_coefficient,
            CASE s.seq
                WHEN 0 THEN 0.1::numeric(2,1)
                ELSE lag(s.coefficient) OVER w
            END AS coefficient_used
        FROM stats AS s
        WINDOW w AS (PARTITION BY s.courier_id ORDER BY s.seq)
    ),
    ins AS (
        INSERT INTO vizgaleva_food.courier_pay (
            year,
            month,
            courier_id,
            amount,
            coefficient_used
        )
        SELECT
            extract(year from c.month_start)::int,
            extract(month from c.month_start)::int,
            c.courier_id,
            round(c.commission_sum * c.coefficient_used, 0),
            c.coefficient_used
        FROM calc AS c
        ON CONFLICT (year, month, courier_id) DO UPDATE
        SET amount = EXCLUDED.amount,
            coefficient_used = EXCLUDED.coefficient_used
    )
    UPDATE vizgaleva_food.courier AS c
    SET coefficient = x.next_coefficient
    FROM calc AS x
    WHERE x.seq = 5
      AND x.courier_id = c.courier_id
      AND c.status
          <> 'уволен'::vizgaleva_food.courier_status;
END;
$procedure$;
