package main

import (
	"fmt"
	"math"
	"sync"
)

const (
	Width       = 100
	Height      = 40
	MeltingTemp = 1538.0 // 鉄の融点(℃)
	AmbientTemp = 25.0
)

type MetalPlate struct {
	Temp [][]float64
	Bead [][]float64
}

func NewMetalPlate() *MetalPlate {
	temp := make([][]float64, Height)
	bead := make([][]float64, Height)
	for i := range temp {
		temp[i] = make([]float64, Width)
		bead[i] = make([]float64, Width)
		for j := range temp[i] {
			temp[i][j] = AmbientTemp
		}
	}
	return &MetalPlate{Temp: temp, Bead: bead}
}

// ApplyTorch 指定座標にアーク熱（電流・電圧ベース）を加える
func (p *MetalPlate) ApplyTorch(cx, cy int, current, voltage float64) {
	heatInput := current * voltage * 0.85 // 熱効率85%
	for y := cy - 3; y <= cy+3; y++ {
		for x := cx - 3; x <= cx+3; x++ {
			if x >= 0 && x < Width && y >= 0 && y < Height {
				dist := math.Hypot(float64(x-cx), float64(y-cy))
				if dist <= 3.0 {
					// ガウス分布による熱源モデル
					p.Temp[y][x] += (heatInput / 10.0) * math.Exp(-dist*dist/2.0)
					if p.Temp[y][x] >= MeltingTemp {
						p.Bead[y][x] += 0.25
					}
				}
			}
		}
	}
}

// StepThermalDiffusion Goroutineを用いて並列に熱拡散を計算
func (p *MetalPlate) StepThermalDiffusion(alpha, cooling float64) {
	nextTemp := make([][]float64, Height)
	for i := range nextTemp {
		nextTemp[i] = make([]float64, Width)
	}

	var wg sync.WaitGroup
	for y := 1; y < Height-1; y++ {
		wg.Add(1)
		go func(row int) {
			defer wg.Done()
			for x := 1; x < Width-1; x++ {
				laplacian := p.Temp[row-1][x] + p.Temp[row+1][x] + p.Temp[row][x-1] + p.Temp[row][x+1] - 4*p.Temp[row][x]
				nextTemp[row][x] = p.Temp[row][x] + alpha*laplacian - cooling*(p.Temp[row][x]-AmbientTemp)
			}
		}(y)
	}
	wg.Wait()
	p.Temp = nextTemp
}

// EvaluateQuality 溶接結果の品質判定
func (p *MetalPlate) EvaluateQuality(targetY int) string {
	var totalBead float64
	var maxTemp float64
	for x := 10; x < Width-10; x++ {
		totalBead += p.Bead[targetY][x]
		if p.Temp[targetY][x] > maxTemp {
			maxTemp = p.Temp[targetY][x]
		}
	}
	avgBead := totalBead / float64(Width-20)
	if avgBead < 0.5 {
		return "判定: 溶け込み不足（電流を上げるか移動速度を落としてください）"
	} else if avgBead > 2.5 {
		return "判定: 溶け落ち・過熱（移動速度を上げてください）"
	}
	return fmt.Sprintf("判定: 良好なビード形成 (平均ビード厚: %.2f mm)", avgBead)
}

func main() {
	plate := NewMetalPlate()
	// X=10からX=90までトーチを移動させながら溶接シミュレーション
	for step := 10; step < 90; step++ {
		plate.ApplyTorch(step, Height/2, 140.0, 22.0) // 140A, 22V
		plate.StepThermalDiffusion(0.2, 0.02)
	}

	fmt.Println("=== Go 溶接シミュレーション結果 ===")
	fmt.Println(plate.EvaluateQuality(Height / 2))
}
