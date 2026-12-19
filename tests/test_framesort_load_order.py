"""Regression cases for the ordered load checker, independent of WoW."""
import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / 'tools'))
from check_addons import check_ordered_load


class LoadOrderTests(unittest.TestCase):
    def setUp(self):
        self.root = pathlib.Path('/repo')
        self.folder = self.root / 'FrameSort'
        self.entry = self.folder / 'FrameSort.toc'
        self.xml = self.folder / 'Load.xml'
        self.namespace = self.folder / 'Namespace.lua'
        self.core = self.folder / 'Core.lua'
        self.init = self.folder / 'Init.lua'
        self.bindings = self.folder / 'Bindings.xml'
        self.references = {self.entry: [self.xml], self.xml: [self.namespace, self.core, self.init]}
        self.expected = {self.xml, self.namespace, self.core, self.init, self.bindings}
        self.deps = {'Init.lua': ('Core.lua',)}

    def check(self):
        return check_ordered_load(self.root, self.entry, self.references, self.expected, self.deps, self.bindings)

    def test_valid(self):
        self.assertEqual(self.check(), ([], ['Namespace.lua', 'Core.lua', 'Init.lua']))

    def test_duplicate(self):
        self.references[self.xml].insert(2, self.core)
        self.assertTrue(any('Duplicate load' in e for e in self.check()[0]))

    def test_cycle(self):
        self.references[self.xml].append(self.entry)
        self.assertTrue(any('Load cycle' in e for e in self.check()[0]))

    def test_order(self):
        self.references[self.xml] = [self.namespace, self.init, self.core]
        self.assertTrue(any('must precede' in e for e in self.check()[0]))

    def test_orphan(self):
        self.expected.add(self.folder / 'Orphan.lua')
        self.assertTrue(any('Unloaded FrameSort script' in e for e in self.check()[0]))

    def test_automatic_bindings(self):
        self.references[self.entry].append(self.bindings)
        self.assertTrue(any('automatically loaded' in e for e in self.check()[0]))


if __name__ == '__main__':
    unittest.main()
