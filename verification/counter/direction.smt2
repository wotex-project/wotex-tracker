; Compare two unequal counters in one session, without a word-size bound.
(set-logic QF_NIA)
(declare-const m Int)
(declare-const x Int)
(declare-const y Int)
(assert (and (>= m 3) (<= 0 x) (< x m) (<= 0 y) (< y m) (distinct x y)))

(define-fun forward () Int (mod (- x y) m))
(define-fun backward () Int (mod (- y x) m))
(define-fun distance () Int (ite (< x y) (+ m (- x y)) (- x y)))

; One correction must agree with Euclidean remainder.
(push 1)
(assert (distinct distance forward))
(check-sat)
(pop 1)

; The distances are complementary, even across a wrap.
(push 1)
(assert (distinct (+ forward backward) m))
(check-sat)
(pop 1)

; A strict half-range comparison selects exactly the shorter direction.
(push 1)
(assert (xor (< (* 2 distance) m) (< forward backward)))
(check-sat)
(pop 1)

; An odd range cannot have a tie.
(push 1)
(assert (= (mod m 2) 1))
(assert (= forward backward))
(check-sat)
(pop 1)

; Negative control. A non-strict comparison admits a forward step both ways.
(push 1)
(assert (and (<= (* 2 forward) m) (<= (* 2 backward) m)))
(check-sat)
(pop 1)
