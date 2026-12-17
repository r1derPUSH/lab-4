# ОБДЗ лаби 4-5: Flask бекенд для БД «Снек-автомати» (Копак Максим, ІР-22)
# Запуск: pip3 install flask pymysql  ->  python3 server.py  ->  http://127.0.0.1:5000
# Шари в одному файлі: DB -> DOMAIN (DTO) -> DAO -> SERVICE -> CONTROLLER -> ROUTES
import os
from dataclasses import dataclass, asdict
from decimal import Decimal
import pymysql
from flask import Flask, Blueprint, jsonify, request

DB_CONFIG = {"host": "127.0.0.1", "port": 3306, "user": "root",
             "password": os.environ.get("DB_PASSWORD", ""),   # пароль задається змінною середовища
             "database": "snack_vending"}

# ======================= DB =======================
def connect():
    return pymysql.connect(**DB_CONFIG, charset="utf8mb4",
                           cursorclass=pymysql.cursors.DictCursor, autocommit=True)

def query(sql, params=None):
    with connect() as c, c.cursor() as cur:
        cur.execute(sql, params); return cur.fetchall()

def execute(sql, params=None):
    with connect() as c, c.cursor() as cur:
        cur.execute(sql, params); return cur.rowcount, cur.lastrowid

def call_procedure(name, params=()):
    with connect() as c, c.cursor() as cur:
        cur.callproc(name, params); return cur.fetchall()

def clean(rows):  # Decimal/дати -> JSON
    return [{k: float(v) if isinstance(v, Decimal) else
             (v if v is None or isinstance(v, (int, float, str)) else str(v))
             for k, v in r.items()} for r in rows]

# ======================= DOMAIN (DTO) =======================
@dataclass
class Location:
    location_id: int; city: str; street: str; building: str; latitude: float; longitude: float
    def to_dto(self): return asdict(self)

@dataclass
class VendingMachine:
    machine_id: int; serial_number: str; location_id: int; installed_on: str
    def to_dto(self): return asdict(self)

@dataclass
class Product:
    product_id: int; brand_id: int; category_id: int; name: str; weight_g: int
    def to_dto(self): return asdict(self)

@dataclass
class Technician:
    technician_id: int; full_name: str; phone: str
    def to_dto(self): return asdict(self)

def make(cls, row):
    return cls(**clean([row])[0])

# ======================= DAO =======================
class GeneralDAO:
    table = pk = ""; columns = []; domain = None

    def find_all(self):
        return [make(self.domain, r) for r in query(f"SELECT * FROM {self.table} ORDER BY {self.pk}")]

    def find_by_id(self, i):
        r = query(f"SELECT * FROM {self.table} WHERE {self.pk}=%s", (i,))
        return make(self.domain, r[0]) if r else None

    def create(self, d):
        _, new_id = execute(f"INSERT INTO {self.table} ({', '.join(self.columns)}) "
                            f"VALUES ({', '.join(['%s'] * len(self.columns))})",
                            [d[c] for c in self.columns])
        return self.find_by_id(new_id)

    def update(self, i, d):
        execute(f"UPDATE {self.table} SET {', '.join(c + '=%s' for c in self.columns)} "
                f"WHERE {self.pk}=%s", [d[c] for c in self.columns] + [i])
        return self.find_by_id(i)

    def delete(self, i):
        return execute(f"DELETE FROM {self.table} WHERE {self.pk}=%s", (i,))[0] > 0

class LocationDAO(GeneralDAO):
    table, pk, domain = "location", "location_id", Location
    columns = ["city", "street", "building", "latitude", "longitude"]
    def find_machines(self, i):   # M:1
        return [make(VendingMachine, r) for r in query("SELECT * FROM vending_machine WHERE location_id=%s", (i,))]

class VendingMachineDAO(GeneralDAO):
    table, pk, domain = "vending_machine", "machine_id", VendingMachine
    columns = ["serial_number", "location_id", "installed_on"]
    def with_products(self):      # M:M через menu_item
        return clean(query("""SELECT vm.machine_id, vm.serial_number, p.product_id, p.name, mi.slot_no, mi.price
            FROM vending_machine vm JOIN menu_item mi ON mi.machine_id=vm.machine_id
            JOIN product p ON p.product_id=mi.product_id ORDER BY vm.machine_id, mi.slot_no"""))

class ProductDAO(GeneralDAO):
    table, pk, domain = "product", "product_id", Product
    columns = ["brand_id", "category_id", "name", "weight_g"]
    def with_machines(self):      # M:M з іншого боку
        return clean(query("""SELECT p.product_id, p.name, vm.machine_id, vm.serial_number, mi.price
            FROM product p JOIN menu_item mi ON mi.product_id=p.product_id
            JOIN vending_machine vm ON vm.machine_id=mi.machine_id ORDER BY p.product_id"""))

class TechnicianDAO(GeneralDAO):
    table, pk, domain = "technician", "technician_id", Technician
    columns = ["full_name", "phone"]

class ProcedureDAO:               # лаба 5
    def insert_technician(self, n, p): return clean(call_procedure("sp_insert_technician", (n, p)))
    def add_menu_item(self, *a):       return clean(call_procedure("sp_add_menu_item", a))
    def noname(self):                  return clean(call_procedure("sp_insert_noname_categories"))
    def price_stat(self, t):           return clean(call_procedure("sp_price_stat", (t,)))
    def split_brands(self):            return clean(call_procedure("sp_split_brands"))

# ======================= SERVICE =======================
class GeneralService:
    def __init__(self, dao): self.dao = dao
    def find_all(self): return self.dao.find_all()
    def find_by_id(self, i): return self.dao.find_by_id(i)
    def create(self, d): self.validate(d); return self.dao.create(d)
    def update(self, i, d):
        if not self.dao.find_by_id(i): return None
        self.validate(d); return self.dao.update(i, d)
    def delete(self, i): return self.dao.delete(i)
    def validate(self, d):
        miss = [c for c in self.dao.columns if d.get(c) in (None, "")]
        if miss: raise ValueError("Не заповнені поля: " + ", ".join(miss))

def group(rows, key, fields, child_key, child_fields):
    """рядки JOIN -> об'єкт зі вкладеним списком"""
    res = {}
    for r in rows:
        o = res.setdefault(r[key], {f: r[f] for f in fields} | {child_key: []})
        o[child_key].append({f: r[f] for f in child_fields})
    return list(res.values())

# ======================= CONTROLLER =======================
def crud_blueprint(name, url, service):
    bp = Blueprint(name, __name__, url_prefix=url)

    @bp.get("")
    def find_all(): return jsonify([o.to_dto() for o in service.find_all()]), 200

    @bp.get("/<int:i>")
    def find_one(i):
        o = service.find_by_id(i)
        return (jsonify(o.to_dto()), 200) if o else (jsonify(error="Не знайдено"), 404)

    @bp.post("")
    def create():
        try: return jsonify(service.create(request.get_json()).to_dto()), 201
        except (ValueError, pymysql.MySQLError) as e: return jsonify(error=str(e)), 400

    @bp.put("/<int:i>")
    def update(i):
        try: o = service.update(i, request.get_json())
        except (ValueError, pymysql.MySQLError) as e: return jsonify(error=str(e)), 400
        return (jsonify(o.to_dto()), 200) if o else (jsonify(error="Не знайдено"), 404)

    @bp.delete("/<int:i>")
    def delete(i):
        try:
            return (jsonify(message=f"Видалено id={i}"), 200) if service.delete(i) \
                else (jsonify(error="Не знайдено"), 404)
        except pymysql.MySQLError as e: return jsonify(error=str(e)), 409
    return bp

loc_s, vm_s = GeneralService(LocationDAO()), GeneralService(VendingMachineDAO())
prod_s, tech_s = GeneralService(ProductDAO()), GeneralService(TechnicianDAO())
proc = ProcedureDAO()

# ======================= ROUTES =======================
app = Flask(__name__)
app.json.ensure_ascii = False
app.json.sort_keys = False

@app.get("/locations/machines")          # M:1
def locations_machines():
    return jsonify([l.to_dto() | {"machines": [m.to_dto() for m in loc_s.dao.find_machines(l.location_id)]}
                    for l in loc_s.find_all()])

@app.get("/machines/products")           # M:M
def machines_products():
    return jsonify(group(vm_s.dao.with_products(), "machine_id", ["machine_id", "serial_number"],
                         "products", ["product_id", "name", "slot_no", "price"]))

@app.get("/products/machines")           # M:M з іншого боку
def products_machines():
    return jsonify(group(prod_s.dao.with_machines(), "product_id", ["product_id", "name"],
                         "machines", ["machine_id", "serial_number", "price"]))

for bp in [crud_blueprint("loc", "/locations", loc_s), crud_blueprint("vm", "/machines", vm_s),
           crud_blueprint("prod", "/products", prod_s), crud_blueprint("tech", "/technicians", tech_s)]:
    app.register_blueprint(bp)

# ----- лаба 5: виклик збережених процедур -----
def run(f, *a, code=200):
    try: return jsonify(f(*a)), code
    except (KeyError, TypeError) as e: return jsonify(error=f"Не вистачає поля: {e}"), 400
    except pymysql.MySQLError as e: return jsonify(error=str(e)), 400

@app.post("/procedures/technician")
def p_tech():
    d = request.get_json(); return run(lambda: proc.insert_technician(d["full_name"], d["phone"]), code=201)

@app.post("/procedures/menu-item")
def p_menu():
    d = request.get_json()
    return run(lambda: proc.add_menu_item(d["serial_number"], d["product_name"], d["slot_no"],
                                          d["price"], d["capacity"], d["current_qty"]), code=201)

@app.post("/procedures/noname-categories")
def p_noname(): return run(proc.noname, code=201)

@app.get("/procedures/price-stat/<t>")
def p_stat(t):
    if t.upper() not in ("MAX", "MIN", "SUM", "AVG"):
        return jsonify(error="Тип має бути MAX, MIN, SUM або AVG"), 400
    return run(proc.price_stat, t)

@app.post("/procedures/split-brands")
def p_split(): return run(proc.split_brands, code=201)

if __name__ == "__main__":
    app.run(debug=True)
