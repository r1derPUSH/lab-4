# ОБДЗ, лабораторна №4. Back-end на Flask

REST API для бази даних **«Снек-автомати»** (варіант 41).
Виконав: **Копак Максим, ІР-22**.

Стек: Python 3.9+, Flask, PyMySQL, MySQL 8.

## Структура

```
server.py               бекенд (усі шари в одному файлі)
sql/snack_vending.sql   створення БД і тестові дані
requirements.txt        залежності
```

## Шари

| Шар | Що робить |
|---|---|
| **DTO (Domain)** | Класи `Location`, `VendingMachine`, `Product`, `Technician`; метод `to_dto()` готує об'єкт до JSON |
| **DAO** | SQL-запити до БД. `GeneralDAO` містить спільний CRUD, нащадки додають запити M:1 і M:M |
| **Service** | `GeneralService`: перевірка обов'язкових полів і виклик DAO |
| **Controller** | `crud_blueprint`: приймає HTTP-запит, викликає Service, повертає JSON і код відповіді |

Шлях запиту: `Controller -> Service -> DAO -> MySQL`, назад дані повертаються як DTO.

## Ендпоінти

### CRUD

| Метод | URL | Дія |
|---|---|---|
| GET | `/locations` | усі локації |
| GET | `/locations/<id>` | одна локація |
| POST | `/locations` | створити локацію |
| PUT | `/locations/<id>` | оновити локацію |
| DELETE | `/locations/<id>` | видалити локацію |
| GET | `/machines` | усі автомати |
| GET | `/machines/<id>` | один автомат |
| POST | `/machines` | створити автомат |
| PUT | `/machines/<id>` | оновити автомат |
| DELETE | `/machines/<id>` | видалити автомат |
| GET | `/products` | усі товари |
| GET | `/products/<id>` | один товар |
| POST | `/products` | створити товар |
| PUT | `/products/<id>` | оновити товар |
| DELETE | `/products/<id>` | видалити товар |
| GET | `/technicians` | усі техніки |
| GET | `/technicians/<id>` | один технік |
| POST | `/technicians` | створити техніка |
| PUT | `/technicians/<id>` | оновити техніка |
| DELETE | `/technicians/<id>` | видалити техніка |

### Зв'язки

| Метод | URL | Зв'язок | Що повертає |
|---|---|---|---|
| GET | `/locations/machines` | M:1 | локації зі списком їхніх автоматів |
| GET | `/machines/products` | M:M | автомати з товарами (через `menu_item`) |
| GET | `/products/machines` | M:M | товари з автоматами, де вони продаються |

### Поля для POST і PUT (усі обов'язкові)

| Ресурс | Поля |
|---|---|
| `/locations` | `city`, `street`, `building`, `latitude`, `longitude` |
| `/machines` | `serial_number`, `location_id`, `installed_on` |
| `/products` | `brand_id`, `category_id`, `name`, `weight_g` |
| `/technicians` | `full_name`, `phone` |

### Коди відповідей

| Код | Коли |
|---|---|
| 200 | успішно |
| 201 | запис створено |
| 400 | не заповнені поля або помилка БД |
| 404 | запис не знайдено |
| 409 | не можна видалити, бо на запис посилаються інші таблиці |

> У `server.py` є також маршрути `/procedures/...`. Вони належать до лабораторної №5 і потребують скрипта зі збереженими процедурами з [репозиторію lab-5](https://github.com/r1derPUSH/lab-5).

## Як запустити

1. Відкрити `sql/snack_vending.sql` у MySQL Workbench і виконати весь скрипт.
   Увага: він видаляє й заново створює таблиці БД `snack_vending`.
2. Встановити залежності:
   ```bash
   pip3 install --break-system-packages flask pymysql
   ```
3. Запустити сервер, вказавши свій пароль користувача `root` у MySQL:
   ```bash
   DB_PASSWORD='ваш_пароль' python3 server.py
   ```
4. Відкрити, наприклад, <http://127.0.0.1:5000/locations>.

Використовуйте саме `127.0.0.1`, а не `localhost`: на Mac порт 5000 займає AirPlay, і `localhost` може потрапити на нього. Адреса `/` маршруту не має і повертає 404.

## Приклади curl

```bash
# отримати всі локації
curl http://127.0.0.1:5000/locations

# POST: створити техніка (у відповіді буде його technician_id)
curl -X POST http://127.0.0.1:5000/technicians \
  -H "Content-Type: application/json" \
  -d '{"full_name": "Тестовий Технік", "phone": "+380000000001"}'

# PUT: оновити техніка (11 замінити на свій technician_id)
curl -X PUT http://127.0.0.1:5000/technicians/11 \
  -H "Content-Type: application/json" \
  -d '{"full_name": "Тестовий Технік Оновлений", "phone": "+380000000002"}'

# DELETE: видалити техніка
curl -X DELETE http://127.0.0.1:5000/technicians/11

# DELETE з помилкою 409: у локації 1 є автомат
curl -X DELETE http://127.0.0.1:5000/locations/1
```
