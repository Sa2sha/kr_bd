"""Проверки Flask. Запуск python -m unittest не меняет данные AutoService."""
import secrets
import unittest
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
from werkzeug.security import generate_password_hash

import access
from app import app, entities, reports
import db


class WebTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.password = secrets.token_urlsafe(16)
        cls.hashed = generate_password_hash(cls.password)
        app.testing = True

    def setUp(self):
        self.client = app.test_client()
        self.client.get('/login')

    def post(self, url, **data):
        with self.client.session_transaction() as state:
            data['_token'] = state['token']
        return self.client.post(url, data=data)

    def login(self, role):
        self.client.get('/login')
        with patch.object(access, 'passwords', return_value={role: self.hashed}):
            self.assertEqual(self.post('/login', role=role, password='wrong').status_code, 200)
            self.assertEqual(self.post('/login', role=role, password=self.password).status_code, 302)

    def test_access(self):
        self.assertEqual(self.client.get('/orders').status_code, 302)
        self.assertEqual(self.client.post('/orders/edit').status_code, 400)
        self.login('warehouse')
        for path in ['/clients', '/orders/edit', '/orders/1/pay', '/reports/revenue', '/staff']:
            self.assertEqual(self.client.get(path).status_code, 403, path)
        self.assertEqual(self.post('/parts/delete?key=A').status_code, 403)
        self.post('/logout')
        self.login('master')
        self.assertEqual(self.post('/receive?key=A').status_code, 403)
        self.assertEqual(self.post('/clients/delete?key=1').status_code, 403)

    def test_vat_access(self):
        for role in ('master', 'warehouse'):
            self.login(role)
            with patch.object(db, 'query') as query:
                self.assertEqual(self.client.get('/vat').status_code, 403)
                self.assertEqual(self.post('/vat', Ставка='5').status_code, 403)
                query.assert_not_called()
            self.post('/logout')
        self.login('director')
        with patch.object(db, 'query', return_value=[{'Ставка': Decimal('22.00')}]) as query:
            self.assertIn('name="Ставка"', self.client.get('/vat').text)
            self.assertIn('notice error', self.post('/vat', Ставка='101').text)
            self.assertFalse(any('UPDATE' in call.args[0] for call in query.call_args_list))
            self.assertEqual(self.post('/vat', Ставка='12,50').status_code, 302)
            self.assertIn('UPDATE dbo.[vw_СтавкаНДС]', query.call_args.args[0])
            self.assertEqual(query.call_args.args[1], Decimal('12.5'))

    def test_order_fields(self):
        self.login('master')
        data = dict(ИДАвтомобиля='1', ИДЗаказчика='1', ИДПлательщика='1',
                    ИДПринявшего='1', КодСпособаОплаты='1', ПробегПриПриёмке='10',
                    ДатаОткрытия='2026-12-29', Номер='ручной', СтавкаНДС='0', СтавкаНДСКопия='0')
        with patch('app.options', return_value={}), patch.object(db, 'save_order', return_value=7) as save:
            html = self.client.get('/orders/edit').text
            self.assertNotIn('name="Номер"', html)
            self.assertNotIn('name="СтавкаНДС"', html)
            self.assertEqual(self.post('/orders/edit', **data).status_code, 302)
            self.assertEqual(save.call_args.args[:2], (None, None))
            self.assertFalse({'Номер', 'СтавкаНДС', 'СтавкаНДСКопия'} & save.call_args.args[2].keys())
            with patch.object(db, 'record', return_value={'Номер': 'ЗН-000007', 'СтавкаНДС': 22}):
                self.assertEqual(self.post('/orders/edit?key=7', **data).status_code, 302)
                self.assertEqual(save.call_args.args[:2], (7, 'ЗН-000007'))

    def test_car_view(self):
        with patch.object(db, 'query', return_value=[{'ИД': 8}]) as query:
            for key, operation in [(None, 'INSERT INTO'), (8, 'UPDATE')]:
                self.assertEqual(db.save_catalog(entities['cars'], key, {'Цвет': 'Белый'}), 8)
                self.assertIn(operation + ' dbo.[vw_Автомобили]', query.call_args.args[0])

    def test_password_setup(self):
        codes = [secrets.token_urlsafe(12) for _ in access.ROLES]
        entries = [p for p in codes for _ in range(2)]
        with TemporaryDirectory() as folder, patch.object(access, 'FILE', Path(folder)/'roles.json'), \
                patch.object(access, 'getpass', side_effect=entries), patch('builtins.print'):
            access.setup()
            for role, password in zip(access.ROLES, codes):
                self.assertNotIn(password, access.FILE.read_text())
                self.client.get('/login')
                self.assertEqual(self.post('/login', role=role, password=password).status_code, 302)
                self.post('/logout')

    def test_views(self):
        for role in access.ROLES:
            self.login(role)
            if role == 'director':
                self.assertEqual(self.client.get('/vat').status_code, 200)
            for section, e in entities.items():
                path = '/' + section
                for url in (path, path+'?q=тест', path+'/edit'):
                    allowed = role in (e.write if url.endswith('/edit') else e.read)
                    r = self.client.get(url)
                    self.assertEqual(r.status_code, 200 if allowed else 403, (role, url))
                if role in e.read:
                    with app.test_request_context():
                        from flask import session
                        session['role'] = role
                        rows = db.query(f'SELECT TOP (1) * FROM dbo.[vw_{e.view}]')
                    if rows:
                        for suffix in ['/card'] + (['/edit'] if role in e.write and not rows[0].get('ДатаЗакрытия') else []):
                            r = self.client.get(path + suffix, query_string={'key':rows[0][e.pk]})
                            self.assertEqual(r.status_code, 200, (role, path, suffix))
            for report in reports:
                allowed = role == 'director' or (report == 'stock' and role == 'warehouse')
                r = self.client.get('/reports/' + report)
                self.assertEqual(r.status_code, 200 if allowed else 403, (role, report))
                self.assertNotIn('notice error', r.text)
            self.post('/logout')
