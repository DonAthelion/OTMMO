# Comprobación mínima de login.comprobar (SHA1 viejo → argon2id, argon2id, contraseña mala). Correr:
#   docker run --rm -v "$PWD":/app -w /app $(docker build -q .) python prueba_login.py
import hashlib
import login

h = hashlib.sha1(b"Clave123").hexdigest()
ok, nuevo = login.comprobar("Clave123", h)
assert ok and nuevo.startswith("$argon2id$"), "SHA1 correcta debe pasar y migrar"
assert login.comprobar("Mala123", h) == (False, None)
assert login.comprobar("Clave123", nuevo) == (True, None), "argon2id correcta, sin rehash"
assert login.comprobar("Mala123", nuevo) == (False, None)
assert login.comprobar("Clave123", "") == (False, None)
assert login.comprobar("Clave123", h.upper())[0], "SHA1 en mayúsculas también"
print("prueba_login: ok")
