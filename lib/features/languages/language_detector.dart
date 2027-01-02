/// Heuristic detection for modern + banking/enterprise languages.
String detectLanguage(String code) {
  final c = code;
  final u = c.toUpperCase();
  bool has(String p) => c.contains(p);
  bool hasU(String p) => u.contains(p);
  if (hasU('IDENTIFICATION DIVISION') || hasU('PROCEDURE DIVISION') || hasU('WORKING-STORAGE')) return 'COBOL';
  if (hasU('EXEC CICS')) return 'COBOL/CICS';
  if (RegExp(r'^//\w+ JOB', multiLine: true).hasMatch(u) || hasU('//STEP')) return 'JCL';
  if (hasU('DEFINE DATA') || hasU('END-DEFINE')) return 'Natural/Adabas';
  if (hasU('REPORT ') && hasU('DATA:') || hasU('WRITE: /')) return 'ABAP';
  if (hasU('CREATE OR REPLACE PROCEDURE') || hasU('BEGIN') && hasU('EXCEPTION WHEN')) return 'PL/SQL';
  if (hasU('SELECT ') && hasU(' FROM ')) return 'SQL';
  if (has('def ') && has(':')) return 'Python';
  if (has('public static void main')) return 'Java';
  if (has('console.log') || has('function ') || has('const ') && has('=>')) return 'JavaScript/TypeScript';
  if (has('#include') && has('std::')) return 'C++';
  if (has('#include')) return 'C';
  if (has('using System;')) return 'C#';
  if (has('package main') && has('func ')) return 'Go';
  if (has('fn main()')) return 'Rust';
  if (has('<?php')) return 'PHP';
  if (has('puts ') || has('def ') && has('end')) return 'Ruby';
  if (has('fun main')) return 'Kotlin';
  if (has('import SwiftUI') || has('let ') && has('var ')) return 'Swift';
  if (has('void main()') && has("import '")) return 'Dart';
  if (hasU('PROGRAM ') && hasU('END PROGRAM')) return 'Fortran';
  if (hasU('PROCEDURE') && hasU('DECLARE')) return 'PL/I';
  if (has('<html') || has('<div')) return 'HTML/CSS';
  if (has('#!/bin/bash') || has('#!/bin/sh')) return 'Shell';
  if (has('SELECT') || hasU('INSERT INTO')) return 'SQL';
  return 'Unknown';
}

const supportedLanguages = [
  'Python','Java','JavaScript/TypeScript','COBOL','C','C++','C#','Go','Rust',
  'PHP','Ruby','Kotlin','Swift','Dart','SQL','HTML/CSS','Shell',
  'PL/I','RPG/ILE','ABAP','PL/SQL','T-SQL','JCL','CICS','IMS','DB2',
  'Natural/Adabas','Progress ABL','MUMPS/M','Fortran','Ada','Delphi/Object Pascal',
  'Visual Basic/VBA','PowerBuilder','SAS','R','Scala','Erlang/Elixir','Haskell','Lua','Perl',
];

String languagePrompt(String code, String action) =>
    'Detected language: ${detectLanguage(code)}. $action this code in plain language. '
    'If it is banking/legacy (COBOL, JCL, CICS, DB2, ABAP, PL/SQL...), explain the '
    'mainframe/core-banking context (batch, transactions, Pix/SPB where relevant) and '
    'modernization options. Code:\n$code';
