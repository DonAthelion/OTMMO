-- OT-MMO: explicación de cada habilidad para el libro de hechizos. Sale de lo que hace el servidor:
-- server/scripts/clases/*.lua y server/scripts/talentos/firmas.lua (fórmulas sin talentos; los talentos las suben).
-- cifra = { min, por nivel, max, por nivel, qué } -> «A tu nivel: min a max de qué»; carga = ms de lanzamiento;
-- area = afecta a tu alrededor (si no tiene alcance, es solo en ti).
LIBRO_DATOS = {
    -- Guardián
    ['Golpe Aturdidor'] = { tipo = 'Ataque', cifra = { 10, 2, 18, 3, 'daño' },
        texto = 'Golpe cuerpo a cuerpo que deja al enemigo inmóvil 2 segundos.' },
    ['Provocación'] = { tipo = 'Control', area = true,
        texto = 'Los enemigos a tu alrededor dejan lo que estén haciendo y pasan a atacarte. Úsala para proteger al grupo.' },
    ['Muro de Escudos'] = { tipo = 'Defensa',
        texto = 'Durante 6 segundos recibes la mitad del daño.' },
    ['Golpe de Escudo'] = { tipo = 'Ataque', rama = true, cifra = { 8, 1.6, 14, 2.4, 'daño' },
        texto = 'Golpe con el escudo que genera el triple de amenaza y te deja un escudo que absorbe 20 + 2 por nivel de daño durante 6 segundos.' },
    ['Tajo Sangriento'] = { tipo = 'Ataque', rama = true, cifra = { 12, 2, 20, 3, 'daño' },
        texto = 'Corte cuerpo a cuerpo que además hace sangrar al enemigo 6 segundos por otro tanto del golpe.' },
    -- Druida
    ['Curación Directa'] = { tipo = 'Curación', cifra = { 25, 3, 35, 4, 'curación' },
        texto = 'Cura a un aliado y le quita la parálisis. Para curar a otro, escribe: curar "Nombre. Sin nombre te curas a ti.' },
    ['Regeneración'] = { tipo = 'Curación', carga = 2000, area = true,
        texto = 'Tú y los jugadores a tu alrededor recuperan 8 de vida cada 2 segundos durante 12 segundos.' },
    ['Raíces'] = { tipo = 'Control', cifra = { 3, 1, 6, 1, 'daño de tierra' },
        texto = 'Raíces que atrapan al enemigo: queda inmóvil 3 segundos.' },
    ['Floración'] = { tipo = 'Curación', rama = true, cifra = { 15, 2, 15, 2, 'curación al instante' },
        texto = 'Cura al instante (un 50 % más si el aliado está por debajo del 35 % de vida) y después 4 + nivel/2 cada 1,5 segundos durante 9 segundos. Para otro: floracion "Nombre.' },
    ['Corteza Protectora'] = { tipo = 'Defensa', rama = true, cifra = { 20, 4, 20, 4, 'de daño absorbido' },
        texto = 'Un aliado (o tú) queda cubierto por una corteza que absorbe daño durante 12 segundos. Para otro: corteza protectora "Nombre.' },
    ['Furia del Cielo'] = { tipo = 'Ataque', rama = true, carga = 1000, cifra = { 16, 3, 24, 5, 'daño de energía' },
        texto = 'Invocas un rayo sobre el enemigo.' },
    -- Hechicero
    ['Proyectil Arcano'] = { tipo = 'Ataque', cifra = { 15, 2, 25, 3, 'daño de energía' },
        texto = 'Proyectil de energía contra un enemigo a distancia.' },
    ['Nova de Hielo'] = { tipo = 'Ataque', carga = 1500, area = true, cifra = { 10, 2, 18, 3, 'daño de hielo' },
        texto = 'Estallido de hielo a tu alrededor que daña a todos los enemigos cercanos y los ralentiza a la mitad 3 segundos.' },
    ['Escudo Arcano'] = { tipo = 'Defensa',
        texto = 'Durante 60 segundos el daño se descuenta de tu maná en vez de tu vida, hasta 50 + 5 por nivel puntos (nunca más que tu maná máximo).' },
    ['Bola de Fuego'] = { tipo = 'Ataque', rama = true, carga = 1200, cifra = { 20, 3, 32, 4, 'daño de fuego' },
        texto = 'Bola de fuego que deja al enemigo ardiendo: 3 golpes de fuego más, uno cada 2 segundos.' },
    ['Lanza de Escarcha'] = { tipo = 'Ataque', rama = true, carga = 1500, cifra = { 18, 3, 28, 4, 'daño de hielo' },
        texto = 'Lanza de hielo que ralentiza al enemigo un 40 % durante 4 segundos.' },
    ['Descarga Arcana'] = { tipo = 'Ataque', rama = true, carga = 1000, cifra = { 12, 2, 20, 3, 'daño de energía' },
        texto = 'Cada descarga suma una carga arcana: +20 % de daño y +50 % de coste por carga, hasta 4. Las cargas se pierden si pasan 15 segundos sin lanzarla.' },
    -- Cazador
    ['Disparo Certero'] = { tipo = 'Ataque', cifra = { 14, 2, 24, 3, 'daño' },
        texto = 'Flecha potente contra un enemigo a distancia. No gasta flechas.' },
    ['Lluvia de Flechas'] = { tipo = 'Ataque', carga = 1500, cifra = { 8, 2, 15, 3, 'daño' },
        texto = 'Lluvia de flechas sobre el enemigo y las casillas de alrededor (3×3) que los ralentiza un 40 % durante 3 segundos.' },
    ['Llamar al Lobo'] = { tipo = 'Mascota',
        texto = 'Aparece tu lobo compañero (su vida y su mordida crecen con tu nivel). Si ya está contigo, lo cura un 40 % y lo trae a tu lado. No funciona en zona protegida.' },
    -- Todas las clases
    ['Montar'] = { tipo = 'Montura', carga = 1500,
        texto = 'Llamas a tu montura (se compran en el establo de Vigilia, junto a la Puerta Oeste). Quédate quieto 1,5 segundos: moverte o recibir un golpe lo corta. Montado vas un 20 % más rápido, pero no puedes atacar ni lanzar hechizos. Úsala otra vez para bajar.' },
    ['Crear Flechas'] = { tipo = 'Apoyo',
        texto = 'Crea 30 flechas. Si ya llevas flechas en la aljaba se suman ahí (hasta 100); si no, van a la mochila.' },
    ['Orden de Caza'] = { tipo = 'Ataque', rama = true, cifra = { 10, 2, 16, 3, 'daño' },
        texto = 'Tu lobo salta junto al enemigo y lo muerde fuerte. Necesitas tener al lobo contigo.' },
    ['Tiro Tensado'] = { tipo = 'Ataque', rama = true, carga = 2000, cifra = { 25, 4, 40, 5, 'daño' },
        texto = 'Tensas el arco 2 segundos y sueltas una flecha muy fuerte. Gasta una flecha; moverte lo corta.' },
}
